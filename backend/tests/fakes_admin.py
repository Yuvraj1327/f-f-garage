"""In-memory stand-ins for the admin management repositories.

The real figures are SQL functions, tested on a real PostgreSQL in
supabase/tests/12_admin_management_test.sql. These fakes hold rows a test puts in and apply
the same filters and paging, so the API tests cover validation, shaping and permissions.
"""

import uuid
from datetime import UTC, date, datetime, timedelta
from decimal import Decimal
from typing import Any
from uuid import UUID

from app.core.errors import ConflictError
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


class FakeAdminInsights:
    def __init__(self) -> None:
        self.customer_rows: list[CustomerSummary] = []
        self.review_rows: list[AdminReviewOut] = []
        self.revenue_rows: list[RevenuePoint] = []
        self.refund_rows: list[AdminRefundOut] = []
        self.report_rows: dict[str, list[dict[str, Any]]] = {
            "bookings": [],
            "payments": [],
            "drivers": [],
        }
        self.calls: list[tuple] = []
        self.fail = False

    def _check(self) -> None:
        if self.fail:
            from app.core.errors import ServiceUnavailableError

            raise ServiceUnavailableError("Database is unavailable")

    def customers(self, *, q, active, has_bookings, sort, customer_id, limit, offset):
        self._check()
        self.calls.append(("customers", q, active, has_bookings, sort, customer_id, limit, offset))
        rows = list(self.customer_rows)
        if customer_id is not None:
            rows = [r for r in rows if r.id == customer_id]
        if active is not None:
            rows = [r for r in rows if r.is_active == active]
        if has_bookings is not None:
            rows = [r for r in rows if (r.bookings_count > 0) == has_bookings]
        if q:
            needle = q.strip().lower()
            rows = [
                r
                for r in rows
                if needle in (r.full_name or "").lower()
                or needle in (r.email or "").lower()
                or needle in (r.phone or "")
            ]
        if sort is CustomerSort.NAME:
            rows.sort(key=lambda r: (r.full_name or "").lower())
        elif sort is CustomerSort.BOOKINGS:
            rows.sort(key=lambda r: -r.bookings_count)
        elif sort is CustomerSort.SPENT:
            rows.sort(key=lambda r: -r.total_spent)
        else:
            rows.sort(key=lambda r: r.created_at, reverse=True)
        return rows[offset : offset + limit], len(rows)

    def reviews(self, *, status, rating, q, limit, offset):
        self._check()
        rows = [r.model_copy() for r in self.review_rows]
        if status is not None:
            rows = [r for r in rows if r.status == status]
        if rating is not None:
            rows = [r for r in rows if r.rating == rating]
        if q:
            needle = q.lower()
            rows = [r for r in rows if needle in (r.comment or "").lower()]
        rows.sort(key=lambda r: r.created_at, reverse=True)
        return rows[offset : offset + limit], len(rows)

    def review_summary(self) -> ReviewSummary:
        self._check()
        rows = self.review_rows
        published = [r for r in rows if r.status == ReviewStatus.PUBLISHED]
        average = (
            (Decimal(sum(r.rating for r in published)) / len(published)).quantize(Decimal("0.01"))
            if published
            else None
        )
        return ReviewSummary(
            total=len(rows),
            published=len(published),
            hidden=len(rows) - len(published),
            average_rating=average,
            by_rating={i: sum(1 for r in rows if r.rating == i) for i in range(1, 6)},
        )

    def revenue(self, *, date_from: date, date_to: date, group: RevenueGroup, tz: str):
        self._check()
        self.calls.append(("revenue", date_from, date_to, group, tz))
        # A bucket is kept when its first day falls in the range's buckets, like the SQL,
        # which filters payments by day and then groups them.
        first = {
            RevenueGroup.DAY: date_from,
            RevenueGroup.WEEK: date_from - timedelta(days=date_from.weekday()),
            RevenueGroup.MONTH: date_from.replace(day=1),
        }[group]
        return [p for p in self.revenue_rows if first <= p.bucket <= date_to]

    def refunds(self, *, q, date_from, date_to, tz, limit, offset):
        self._check()
        self.calls.append(("refunds", q, date_from, date_to, tz, limit, offset))
        rows = [r.model_copy() for r in self.refund_rows]
        if q:
            needle = q.lower()
            rows = [r for r in rows if needle in (r.customer_name or "").lower()]
        if date_from:
            rows = [r for r in rows if r.created_at.date() >= date_from]
        if date_to:
            rows = [r for r in rows if r.created_at.date() <= date_to]
        rows.sort(key=lambda r: r.created_at, reverse=True)
        total_amount = sum((r.amount for r in rows), Decimal("0"))
        return rows[offset : offset + limit], len(rows), total_amount

    def _report(self, kind: str, limit: int):
        self._check()
        rows = self.report_rows[kind]
        return rows[:limit], len(rows)

    def report_bookings(self, *, date_from, date_to, limit):
        self.calls.append(("report_bookings", date_from, date_to, limit))
        return self._report("bookings", limit)

    def report_payments(self, *, date_from, date_to, tz, limit):
        self.calls.append(("report_payments", date_from, date_to, tz, limit))
        return self._report("payments", limit)

    def report_drivers(self, *, date_from, date_to, limit):
        self.calls.append(("report_drivers", date_from, date_to, limit))
        return self._report("drivers", limit)


class FakeReviews:
    def __init__(self) -> None:
        self.by_booking: dict[UUID, ReviewOut] = {}

    def create(self, *, booking_id, customer_id, rating, comment) -> ReviewOut:
        if booking_id in self.by_booking:
            raise ConflictError("This booking has already been reviewed")
        review = ReviewOut(
            id=uuid.uuid4(),
            booking_id=booking_id,
            rating=rating,
            comment=comment,
            status=ReviewStatus.PUBLISHED,
            created_at=datetime.now(UTC),
        )
        self.by_booking[booking_id] = review
        return review

    def get_for_booking(self, booking_id: UUID) -> ReviewOut | None:
        return self.by_booking.get(booking_id)

    def moderate(self, review_id: UUID, *, status: ReviewStatus, admin_id: UUID):
        for booking_id, review in self.by_booking.items():
            if review.id == review_id:
                self.by_booking[booking_id] = review.model_copy(update={"status": status})
                return ReviewModerated(id=review_id, status=status, moderated_at=datetime.now(UTC))
        return None
