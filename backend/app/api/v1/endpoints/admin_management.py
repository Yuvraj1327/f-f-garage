"""Admin-only: customers, reviews, revenue analytics, refunds, reports and the admin
notification feed. Customers write reviews through `/bookings/{id}/review` (see `reviews`)."""

from datetime import date
from typing import Annotated
from uuid import UUID

from fastapi import APIRouter, Query, Response, status

from app.api.auth import AdminDep, CustomerDep
from app.api.deps import (
    AdminManagementServiceDep,
    NotificationServiceDep,
    ReviewServiceDep,
)
from app.schemas.admin_management import (
    AdminRefundPage,
    AdminReviewPage,
    BookingReviewState,
    CustomerDetail,
    CustomerPage,
    CustomerSort,
    ReportKind,
    ReportOut,
    RevenueGroup,
    RevenueOut,
    ReviewCreate,
    ReviewModerated,
    ReviewModeration,
    ReviewOut,
    ReviewStatus,
    ReviewSummary,
)
from app.schemas.tracking import MarkReadRequest, MarkReadResult, NotificationPage, UnreadCount

customers_router = APIRouter(prefix="/admin/customers", tags=["Admin: customers"])
reviews_router = APIRouter(prefix="/admin/reviews", tags=["Admin: reviews"])
analytics_router = APIRouter(prefix="/admin/analytics", tags=["Admin: analytics"])
refunds_router = APIRouter(prefix="/admin/refunds", tags=["Admin: refunds"])
reports_router = APIRouter(prefix="/admin/reports", tags=["Admin: reports"])
notifications_router = APIRouter(prefix="/admin/notifications", tags=["Admin: notifications"])
customer_review_router = APIRouter(tags=["Reviews"])

_ADMIN = {
    401: {"description": "Missing, invalid or expired access token"},
    403: {"description": "Admin access required"},
}
_CUSTOMER = {
    401: {"description": "Missing, invalid or expired access token"},
    403: {"description": "Only customers can use this endpoint"},
    404: {"description": "No such booking (or not yours)"},
}
_RANGE = {**_ADMIN, 422: {"description": "Invalid date range"}}

Limit = Annotated[int, Query(ge=1, le=100)]
Offset = Annotated[int, Query(ge=0, le=100_000)]
Search = Annotated[str | None, Query(max_length=60)]


# ---- customers ----------------------------------------------------------------------------
@customers_router.get(
    "", response_model=CustomerPage, summary="Search and list customers", responses=_ADMIN
)
def list_customers(
    _admin: AdminDep,
    service: AdminManagementServiceDep,
    q: Annotated[str | None, Query(max_length=60, description="Name, email or phone")] = None,
    active: Annotated[bool | None, Query(description="Only active / disabled accounts")] = None,
    has_bookings: Annotated[
        bool | None, Query(description="Only those who did / never booked")
    ] = None,
    sort: CustomerSort = CustomerSort.NEWEST,
    limit: Limit = 25,
    offset: Offset = 0,
) -> CustomerPage:
    return service.customers(
        q=q, active=active, has_bookings=has_bookings, sort=sort, limit=limit, offset=offset
    )


@customers_router.get(
    "/{customer_id}",
    response_model=CustomerDetail,
    summary="One customer with their latest bookings",
    responses={**_ADMIN, 404: {"description": "No such customer"}},
)
def get_customer(
    customer_id: UUID, _admin: AdminDep, service: AdminManagementServiceDep
) -> CustomerDetail:
    return service.customer_detail(customer_id)


# ---- reviews ------------------------------------------------------------------------------
@reviews_router.get("", response_model=AdminReviewPage, summary="List reviews", responses=_ADMIN)
def list_reviews(
    _admin: AdminDep,
    service: ReviewServiceDep,
    review_status: Annotated[ReviewStatus | None, Query(alias="status")] = None,
    rating: Annotated[int | None, Query(ge=1, le=5)] = None,
    q: Annotated[
        str | None, Query(max_length=60, description="Comment, service or customer")
    ] = None,
    limit: Limit = 25,
    offset: Offset = 0,
) -> AdminReviewPage:
    return service.admin_list(status=review_status, rating=rating, q=q, limit=limit, offset=offset)


@reviews_router.get(
    "/summary", response_model=ReviewSummary, summary="Review totals and average", responses=_ADMIN
)
def review_summary(_admin: AdminDep, service: ReviewServiceDep) -> ReviewSummary:
    """The average counts published reviews only."""
    return service.summary()


@reviews_router.patch(
    "/{review_id}",
    response_model=ReviewModerated,
    summary="Publish or hide a review",
    responses={**_ADMIN, 404: {"description": "No such review"}},
)
def moderate_review(
    review_id: UUID,
    payload: ReviewModeration,
    admin: AdminDep,
    service: ReviewServiceDep,
) -> ReviewModerated:
    return service.moderate(admin, review_id, payload.status)


# ---- customer side of reviews -------------------------------------------------------------
@customer_review_router.get(
    "/bookings/{booking_id}/review",
    response_model=BookingReviewState,
    summary="Can I review this booking, and what did I write",
    responses=_CUSTOMER,
)
def booking_review(
    booking_id: UUID, customer: CustomerDep, service: ReviewServiceDep
) -> BookingReviewState:
    return service.state(customer, booking_id)


@customer_review_router.post(
    "/bookings/{booking_id}/review",
    response_model=ReviewOut,
    status_code=status.HTTP_201_CREATED,
    summary="Rate a completed booking",
    responses={
        **_CUSTOMER,
        409: {"description": "The service is not completed yet, or it was already reviewed"},
    },
)
def submit_review(
    booking_id: UUID, payload: ReviewCreate, customer: CustomerDep, service: ReviewServiceDep
) -> ReviewOut:
    return service.submit(customer, booking_id, payload)


# ---- analytics ----------------------------------------------------------------------------
@analytics_router.get(
    "/revenue",
    response_model=RevenueOut,
    summary="Revenue by day, week or month",
    responses=_RANGE,
)
def revenue(
    _admin: AdminDep,
    service: AdminManagementServiceDep,
    date_from: Annotated[
        date | None, Query(alias="from", description="Default: 30 days ago")
    ] = None,
    date_to: Annotated[date | None, Query(alias="to", description="Default: today")] = None,
    group: RevenueGroup = RevenueGroup.DAY,
) -> RevenueOut:
    """Collected = successful payments, refunded = recorded refunds, net = the difference.
    Days are business-time days; weeks start on Monday. Empty buckets are returned as zero."""
    return service.revenue(date_from=date_from, date_to=date_to, group=group)


# ---- refunds ------------------------------------------------------------------------------
@refunds_router.get(
    "", response_model=AdminRefundPage, summary="Recorded refunds", responses=_RANGE
)
def list_refunds(
    _admin: AdminDep,
    service: AdminManagementServiceDep,
    q: Annotated[
        str | None,
        Query(max_length=60, description="Customer, booking number (FF-000123) or payment id"),
    ] = None,
    date_from: Annotated[date | None, Query(alias="from")] = None,
    date_to: Annotated[date | None, Query(alias="to")] = None,
    limit: Limit = 25,
    offset: Offset = 0,
) -> AdminRefundPage:
    return service.refunds(q=q, date_from=date_from, date_to=date_to, limit=limit, offset=offset)


# ---- reports ------------------------------------------------------------------------------
@reports_router.get(
    "/{kind}",
    response_model=ReportOut,
    summary="Preview a report",
    responses=_RANGE,
)
def report_preview(
    kind: ReportKind,
    _admin: AdminDep,
    service: AdminManagementServiceDep,
    date_from: Annotated[date | None, Query(alias="from")] = None,
    date_to: Annotated[date | None, Query(alias="to")] = None,
) -> ReportOut:
    """The first rows of the report; `total` is how many rows the range really has."""
    return service.report(kind, date_from=date_from, date_to=date_to, export=False)


@reports_router.get(
    "/{kind}/export",
    summary="Download a report as CSV",
    response_class=Response,
    responses={**_RANGE, 200: {"content": {"text/csv": {}}}},
)
def report_export(
    kind: ReportKind,
    _admin: AdminDep,
    service: AdminManagementServiceDep,
    date_from: Annotated[date | None, Query(alias="from")] = None,
    date_to: Annotated[date | None, Query(alias="to")] = None,
) -> Response:
    """At most 5,000 rows; `X-Report-Truncated: true` says the range had more."""
    report = service.report(kind, date_from=date_from, date_to=date_to, export=True)
    name = f"ff-{kind.value}-{report.date_from.isoformat()}-to-{report.date_to.isoformat()}.csv"
    return Response(
        content=service.to_csv(report),
        media_type="text/csv; charset=utf-8",
        headers={
            "Content-Disposition": f'attachment; filename="{name}"',
            "X-Report-Total": str(report.total),
            "X-Report-Truncated": "true" if report.truncated else "false",
            "Cache-Control": "no-store",
        },
    )


# ---- admin notifications ------------------------------------------------------------------
@notifications_router.get(
    "", response_model=NotificationPage, summary="My admin notifications", responses=_ADMIN
)
def list_notifications(
    admin: AdminDep,
    service: NotificationServiceDep,
    unread_only: bool = False,
    limit: Limit = 20,
    offset: Offset = 0,
) -> NotificationPage:
    """New paid bookings, paid bookings that were cancelled, payments needing review and
    new reviews. Each admin has their own copy and read state."""
    return service.list_page(admin, unread_only=unread_only, limit=limit, offset=offset)


@notifications_router.get(
    "/unread-count", response_model=UnreadCount, summary="How many are unread", responses=_ADMIN
)
def unread_count(admin: AdminDep, service: NotificationServiceDep) -> UnreadCount:
    return service.unread_count(admin)


@notifications_router.post(
    "/read", response_model=MarkReadResult, summary="Mark notifications as read", responses=_ADMIN
)
def mark_read(
    payload: MarkReadRequest, admin: AdminDep, service: NotificationServiceDep
) -> MarkReadResult:
    """Send `ids` to mark those, or omit it to mark all. Safe to repeat."""
    return service.mark_read(admin, payload.ids)
