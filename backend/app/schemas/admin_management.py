"""Admin management: customers, reviews, revenue analytics, refunds and reports.

Money is Decimal and is never recomputed here: collected = successful payments,
refunded = recorded refunds, net = the difference (the dashboard's rule).
"""

from datetime import date, datetime
from decimal import Decimal
from enum import StrEnum
from typing import Annotated
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, computed_field

from app.domain.enums import BookingStatus
from app.schemas.common import optional_text


def _money(value: Decimal) -> Decimal:
    return value.quantize(Decimal("0.01"))


# ---- customers ----------------------------------------------------------------------------
class CustomerSort(StrEnum):
    NEWEST = "newest"
    NAME = "name"
    BOOKINGS = "bookings"
    SPENT = "spent"


class CustomerSummary(BaseModel):
    """One customer with figures worked out from their bookings and payments."""

    id: UUID
    full_name: str | None = None
    email: str | None = None
    phone: str | None = None
    is_active: bool
    created_at: datetime
    bookings_count: int = 0
    completed_count: int = 0
    # Successful payments minus recorded refunds.
    total_spent: Decimal = Decimal("0.00")
    last_booking_at: datetime | None = None


class CustomerPage(BaseModel):
    items: list[CustomerSummary]
    total: int
    limit: int
    offset: int


class CustomerBookingBrief(BaseModel):
    id: UUID
    booking_code: str
    status: BookingStatus
    service_name: str
    package_name: str
    scheduled_date: date
    total_amount: Decimal


class CustomerDetail(BaseModel):
    customer: CustomerSummary
    # The newest bookings (at most `recent_limit`); `customer.bookings_count` is the true total.
    recent_bookings: list[CustomerBookingBrief]
    recent_limit: int


# ---- reviews ------------------------------------------------------------------------------
class ReviewStatus(StrEnum):
    PUBLISHED = "published"
    HIDDEN = "hidden"


class ReviewCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    rating: Annotated[int, Field(ge=1, le=5)]
    comment: Annotated[str | None, optional_text(1000)] = None


class ReviewOut(BaseModel):
    """A customer's own review of one of their bookings."""

    id: UUID
    booking_id: UUID
    rating: int
    comment: str | None = None
    status: ReviewStatus
    created_at: datetime


class BookingReviewState(BaseModel):
    """What the app needs to decide whether to offer "rate this service"."""

    can_review: bool
    review: ReviewOut | None = None


class AdminReviewOut(BaseModel):
    id: UUID
    booking_id: UUID
    booking_number: int
    booking_code: str = ""
    customer_id: UUID
    customer_name: str | None = None
    service_name: str
    package_name: str
    rating: int
    comment: str | None = None
    status: ReviewStatus
    created_at: datetime
    moderated_at: datetime | None = None


class AdminReviewPage(BaseModel):
    items: list[AdminReviewOut]
    total: int
    limit: int
    offset: int


class ReviewSummary(BaseModel):
    total: int = 0
    published: int = 0
    hidden: int = 0
    # Average of the published reviews; null when there are none.
    average_rating: Decimal | None = None
    # Every star count is present, 1 to 5.
    by_rating: dict[int, int] = Field(default_factory=lambda: {i: 0 for i in range(1, 6)})


class ReviewModeration(BaseModel):
    model_config = ConfigDict(extra="forbid")

    status: ReviewStatus


class ReviewModerated(BaseModel):
    id: UUID
    status: ReviewStatus
    moderated_at: datetime | None = None


# ---- revenue analytics --------------------------------------------------------------------
class RevenueGroup(StrEnum):
    DAY = "day"
    WEEK = "week"
    MONTH = "month"


class RevenuePoint(BaseModel):
    """Money in one day, week (starting Monday) or month, in the business time zone."""

    bucket: date
    collected: Decimal = Decimal("0.00")
    refunded: Decimal = Decimal("0.00")
    payments: int = 0
    refunds: int = 0

    @computed_field  # type: ignore[prop-decorator]
    @property
    def net(self) -> Decimal:
        return _money(self.collected) - _money(self.refunded)


class RevenueTotals(BaseModel):
    collected: Decimal
    refunded: Decimal
    net: Decimal
    payments: int
    refunds: int


class RevenueOut(BaseModel):
    date_from: date
    date_to: date
    group: RevenueGroup
    timezone: str
    totals: RevenueTotals
    # Every bucket in the range, oldest first (empty ones are zero).
    points: list[RevenuePoint]


# ---- refunds ------------------------------------------------------------------------------
class AdminRefundOut(BaseModel):
    id: UUID
    payment_id: UUID
    booking_id: UUID
    booking_number: int
    booking_code: str = ""
    customer_id: UUID
    customer_name: str | None = None
    amount: Decimal
    note: str | None = None
    recorded_by_name: str | None = None
    created_at: datetime
    payment_amount: Decimal
    payment_status: str
    payment_method: str | None = None
    payment_reference: str | None = None
    # Everything refunded on this payment so far, and whether that is all of it.
    refunded_on_payment: Decimal
    coverage: str


class AdminRefundPage(BaseModel):
    items: list[AdminRefundOut]
    # Sum of the refunds matching the filters (all pages), so the header is exact.
    total: int
    total_amount: Decimal
    limit: int
    offset: int


# ---- reports ------------------------------------------------------------------------------
class ReportKind(StrEnum):
    BOOKINGS = "bookings"
    PAYMENTS = "payments"
    DRIVERS = "drivers"


class ReportColumn(BaseModel):
    key: str
    label: str


class ReportOut(BaseModel):
    kind: ReportKind
    title: str
    date_from: date
    date_to: date
    columns: list[ReportColumn]
    # One list per row, in column order; every cell is already formatted text.
    rows: list[list[str]]
    # Rows that match the range, and whether `rows` holds fewer than that.
    total: int
    truncated: bool


MAX_RANGE_DAYS = 366
