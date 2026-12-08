"""Read-only admin figures (customers, reviews, revenue, refunds, reports) and the reviews table.

The reads are SQL functions that only the service role may call (migration
20261210100000); the API checks the caller is an admin first. Reviews are written here
only after the service has checked the booking is the customer's and is completed.
"""

from datetime import UTC, date, datetime
from decimal import Decimal
from typing import Any, Protocol
from uuid import UUID

from supabase import Client

from app.db.postgrest import run
from app.schemas.admin_management import (
    AdminRefundOut,
    AdminReviewOut,
    CustomerSort,
    CustomerSummary,
    RevenueGroup,
    RevenuePoint,
    ReviewModerated,
    ReviewOut,
    ReviewStatus,
    ReviewSummary,
)

REVIEWS = "reviews"


class AdminInsightsRepository(Protocol):
    def customers(
        self,
        *,
        q: str | None,
        active: bool | None,
        has_bookings: bool | None,
        sort: CustomerSort,
        customer_id: UUID | None,
        limit: int,
        offset: int,
    ) -> tuple[list[CustomerSummary], int]:
        """A page of customers and how many match."""
        ...

    def reviews(
        self,
        *,
        status: ReviewStatus | None,
        rating: int | None,
        q: str | None,
        limit: int,
        offset: int,
    ) -> tuple[list[AdminReviewOut], int]: ...

    def review_summary(self) -> ReviewSummary: ...

    def revenue(
        self, *, date_from: date, date_to: date, group: RevenueGroup, tz: str
    ) -> list[RevenuePoint]:
        """Only the buckets that have payments or refunds, oldest first."""
        ...

    def refunds(
        self,
        *,
        q: str | None,
        date_from: date | None,
        date_to: date | None,
        tz: str,
        limit: int,
        offset: int,
    ) -> tuple[list[AdminRefundOut], int, Decimal]:
        """A page of refunds, how many match and their total amount."""
        ...

    def report_bookings(
        self, *, date_from: date, date_to: date, limit: int
    ) -> tuple[list[dict[str, Any]], int]: ...

    def report_payments(
        self, *, date_from: date, date_to: date, tz: str, limit: int
    ) -> tuple[list[dict[str, Any]], int]: ...

    def report_drivers(
        self, *, date_from: date, date_to: date, limit: int
    ) -> tuple[list[dict[str, Any]], int]: ...


class ReviewRepository(Protocol):
    def create(
        self, *, booking_id: UUID, customer_id: UUID, rating: int, comment: str | None
    ) -> ReviewOut:
        """Raises ConflictError when the booking already has a review."""
        ...

    def get_for_booking(self, booking_id: UUID) -> ReviewOut | None: ...

    def moderate(
        self, review_id: UUID, *, status: ReviewStatus, admin_id: UUID
    ) -> ReviewModerated | None:
        """None when there is no such review."""
        ...


def _total(rows: list[dict[str, Any]]) -> int:
    return int(rows[0]["total_count"]) if rows else 0


def _page_out(rows: list[dict[str, Any]]) -> list[dict[str, Any]]:
    return [{k: v for k, v in row.items() if k != "total_count"} for row in rows]


def _date(value: date) -> str:
    return value.isoformat()


class SupabaseAdminInsightsRepository:
    def __init__(self, client: Client) -> None:
        self._client = client

    def _rpc(self, name: str, params: dict[str, Any]) -> list[dict[str, Any]]:
        return run(self._client.rpc(name, params))

    def customers(
        self,
        *,
        q: str | None,
        active: bool | None,
        has_bookings: bool | None,
        sort: CustomerSort,
        customer_id: UUID | None,
        limit: int,
        offset: int,
    ) -> tuple[list[CustomerSummary], int]:
        rows = self._rpc(
            "admin_customer_list",
            {
                "p_q": q,
                "p_active": active,
                "p_has_bookings": has_bookings,
                "p_sort": sort.value,
                "p_id": str(customer_id) if customer_id else None,
                "p_limit": limit,
                "p_offset": offset,
            },
        )
        return [CustomerSummary.model_validate(r) for r in rows], _total(rows)

    def reviews(
        self,
        *,
        status: ReviewStatus | None,
        rating: int | None,
        q: str | None,
        limit: int,
        offset: int,
    ) -> tuple[list[AdminReviewOut], int]:
        rows = self._rpc(
            "admin_review_list",
            {
                "p_status": status.value if status else None,
                "p_rating": rating,
                "p_q": q,
                "p_limit": limit,
                "p_offset": offset,
            },
        )
        return [AdminReviewOut.model_validate(r) for r in rows], _total(rows)

    def review_summary(self) -> ReviewSummary:
        rows = self._rpc("admin_review_summary", {})
        if not rows:
            return ReviewSummary()
        row = rows[0]
        by_rating = {i: 0 for i in range(1, 6)}
        for key, count in (row.get("by_rating") or {}).items():
            by_rating[int(key)] = int(count)
        average = row.get("average_rating")
        return ReviewSummary(
            total=int(row.get("total") or 0),
            published=int(row.get("published") or 0),
            hidden=int(row.get("hidden") or 0),
            average_rating=Decimal(str(average)) if average is not None else None,
            by_rating=by_rating,
        )

    def revenue(
        self, *, date_from: date, date_to: date, group: RevenueGroup, tz: str
    ) -> list[RevenuePoint]:
        rows = self._rpc(
            "admin_revenue_series",
            {
                "p_from": _date(date_from),
                "p_to": _date(date_to),
                "p_group": group.value,
                "p_tz": tz,
            },
        )
        return [RevenuePoint.model_validate(r) for r in rows]

    def refunds(
        self,
        *,
        q: str | None,
        date_from: date | None,
        date_to: date | None,
        tz: str,
        limit: int,
        offset: int,
    ) -> tuple[list[AdminRefundOut], int, Decimal]:
        rows = self._rpc(
            "admin_refund_list",
            {
                "p_q": q,
                "p_from": _date(date_from) if date_from else None,
                "p_to": _date(date_to) if date_to else None,
                "p_tz": tz,
                "p_limit": limit,
                "p_offset": offset,
            },
        )
        amount = Decimal(str(rows[0]["total_amount"])) if rows else Decimal("0")
        return [AdminRefundOut.model_validate(r) for r in rows], _total(rows), amount

    def report_bookings(
        self, *, date_from: date, date_to: date, limit: int
    ) -> tuple[list[dict[str, Any]], int]:
        rows = self._rpc(
            "admin_report_bookings",
            {"p_from": _date(date_from), "p_to": _date(date_to), "p_limit": limit},
        )
        return _page_out(rows), _total(rows)

    def report_payments(
        self, *, date_from: date, date_to: date, tz: str, limit: int
    ) -> tuple[list[dict[str, Any]], int]:
        rows = self._rpc(
            "admin_report_payments",
            {"p_from": _date(date_from), "p_to": _date(date_to), "p_tz": tz, "p_limit": limit},
        )
        return _page_out(rows), _total(rows)

    def report_drivers(
        self, *, date_from: date, date_to: date, limit: int
    ) -> tuple[list[dict[str, Any]], int]:
        rows = self._rpc(
            "admin_report_drivers",
            {"p_from": _date(date_from), "p_to": _date(date_to), "p_limit": limit},
        )
        return _page_out(rows), _total(rows)


class SupabaseReviewRepository:
    def __init__(self, client: Client) -> None:
        self._client = client

    def create(
        self, *, booking_id: UUID, customer_id: UUID, rating: int, comment: str | None
    ) -> ReviewOut:
        rows = run(
            self._client.table(REVIEWS).insert(
                {
                    "booking_id": str(booking_id),
                    "customer_id": str(customer_id),
                    "rating": rating,
                    "comment": comment,
                }
            ),
            conflict="This booking has already been reviewed",
        )
        return ReviewOut.model_validate(rows[0])

    def get_for_booking(self, booking_id: UUID) -> ReviewOut | None:
        rows = run(
            self._client.table(REVIEWS).select("*").eq("booking_id", str(booking_id)).limit(1)
        )
        return ReviewOut.model_validate(rows[0]) if rows else None

    def moderate(
        self, review_id: UUID, *, status: ReviewStatus, admin_id: UUID
    ) -> ReviewModerated | None:
        rows = run(
            self._client.table(REVIEWS)
            .update(
                {
                    "status": status.value,
                    "moderated_by": str(admin_id),
                    "moderated_at": datetime.now(UTC).isoformat(),
                }
            )
            .eq("id", str(review_id))
        )
        return ReviewModerated.model_validate(rows[0]) if rows else None
