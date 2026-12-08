"""Admin management: customers, revenue analytics, refunds and reports.

Everything here reads what the database already works out; the only arithmetic is adding
up buckets and formatting cells. Money rules are the dashboard's: collected = successful
payments, refunded = recorded refunds, net = the difference.
"""

import csv
import io
from collections.abc import Callable
from datetime import date, datetime, timedelta
from decimal import Decimal
from typing import Any
from uuid import UUID
from zoneinfo import ZoneInfo

from app.core.config import Settings
from app.core.errors import NotFoundError, UnprocessableError
from app.db.admin_management_repository import AdminInsightsRepository
from app.db.booking_repository import BookingRepository
from app.domain import booking as rules
from app.schemas.admin_management import (
    MAX_RANGE_DAYS,
    AdminRefundPage,
    CustomerBookingBrief,
    CustomerDetail,
    CustomerPage,
    CustomerSort,
    ReportColumn,
    ReportKind,
    ReportOut,
    RevenueGroup,
    RevenueOut,
    RevenuePoint,
    RevenueTotals,
)

PREVIEW_ROWS = 50
MAX_EXPORT_ROWS = 5000
RECENT_BOOKINGS = 10

_ZERO = Decimal("0.00")
_FORMULA_STARTS = ("=", "+", "-", "@", "\t", "\r")


def _money(value: Any) -> Decimal:
    return Decimal(str(value or 0)).quantize(Decimal("0.01"))


def bucket_start(day: date, group: RevenueGroup) -> date:
    """The first day of the day / week (Monday) / month that contains `day`."""
    if group is RevenueGroup.WEEK:
        return day - timedelta(days=day.weekday())
    if group is RevenueGroup.MONTH:
        return day.replace(day=1)
    return day


def next_bucket(day: date, group: RevenueGroup) -> date:
    if group is RevenueGroup.WEEK:
        return day + timedelta(days=7)
    if group is RevenueGroup.MONTH:
        return (day.replace(day=28) + timedelta(days=4)).replace(day=1)
    return day + timedelta(days=1)


def csv_safe(value: str) -> str:
    """A cell that starts with = + - @ would run as a formula in a spreadsheet."""
    return "'" + value if value.startswith(_FORMULA_STARTS) else value


# Each report: title, then (key, label) columns.
_COLUMNS: dict[ReportKind, tuple[str, list[tuple[str, str]]]] = {
    ReportKind.BOOKINGS: (
        "Bookings report",
        [
            ("booking", "Booking"),
            ("scheduled_date", "Scheduled date"),
            ("status", "Status"),
            ("customer", "Customer"),
            ("phone", "Phone"),
            ("service", "Service"),
            ("package", "Package"),
            ("vehicle", "Vehicle"),
            ("city", "City"),
            ("pincode", "PIN code"),
            ("driver", "Driver"),
            ("total", "Total amount"),
            ("paid", "Paid"),
            ("refunded", "Refunded"),
            ("created", "Created"),
        ],
    ),
    ReportKind.PAYMENTS: (
        "Revenue report (payments)",
        [
            ("created", "Created"),
            ("paid_at", "Paid at"),
            ("booking", "Booking"),
            ("customer", "Customer"),
            ("kind", "Kind"),
            ("status", "Status"),
            ("amount", "Amount"),
            ("method", "Method"),
            ("reference", "Reference"),
            ("refunded", "Refunded"),
        ],
    ),
    ReportKind.DRIVERS: (
        "Driver performance report",
        [
            ("driver", "Driver"),
            ("login_id", "Login ID"),
            ("active", "Active"),
            ("assigned", "Jobs assigned"),
            ("completed", "Jobs completed"),
            ("value", "Completed value"),
        ],
    ),
}


class AdminManagementService:
    def __init__(
        self,
        insights: AdminInsightsRepository,
        bookings: BookingRepository,
        settings: Settings,
        *,
        clock: Callable[[ZoneInfo], datetime] | None = None,
    ) -> None:
        self._insights = insights
        self._bookings = bookings
        self._tz_name = settings.business_timezone
        self._tz = ZoneInfo(settings.business_timezone)
        self._clock = clock or (lambda tz: datetime.now(tz))

    # ---- dates -----------------------------------------------------------------------
    def _today(self) -> date:
        return self._clock(self._tz).date()

    def _range(self, date_from: date | None, date_to: date | None) -> tuple[date, date]:
        end = date_to or self._today()
        start = date_from or end - timedelta(days=29)
        if start > end:
            raise UnprocessableError("The start date must not be after the end date")
        if (end - start).days + 1 > MAX_RANGE_DAYS:
            raise UnprocessableError(f"Choose a range of at most {MAX_RANGE_DAYS} days")
        return start, end

    def _local(self, value: datetime | str | None) -> str:
        if value is None:
            return ""
        if isinstance(value, str):
            value = datetime.fromisoformat(value)
        return value.astimezone(self._tz).strftime("%Y-%m-%d %H:%M")

    # ---- customers -------------------------------------------------------------------
    def customers(
        self,
        *,
        q: str | None,
        active: bool | None,
        has_bookings: bool | None,
        sort: CustomerSort,
        limit: int,
        offset: int,
    ) -> CustomerPage:
        items, total = self._insights.customers(
            q=q,
            active=active,
            has_bookings=has_bookings,
            sort=sort,
            customer_id=None,
            limit=limit,
            offset=offset,
        )
        return CustomerPage(items=items, total=total, limit=limit, offset=offset)

    def customer_detail(self, customer_id: UUID) -> CustomerDetail:
        items, _ = self._insights.customers(
            q=None,
            active=None,
            has_bookings=None,
            sort=CustomerSort.NEWEST,
            customer_id=customer_id,
            limit=1,
            offset=0,
        )
        if not items:
            raise NotFoundError("Customer not found")
        records, _ = self._bookings.search(customer_id=customer_id, limit=RECENT_BOOKINGS, offset=0)
        return CustomerDetail(
            customer=items[0],
            recent_bookings=[
                CustomerBookingBrief(
                    id=r.id,
                    booking_code=rules.booking_code(r.booking_number),
                    status=r.status,
                    service_name=r.service_name,
                    package_name=r.package_name,
                    scheduled_date=r.scheduled_date,
                    total_amount=r.total_amount,
                )
                for r in records
            ],
            recent_limit=RECENT_BOOKINGS,
        )

    # ---- revenue ---------------------------------------------------------------------
    def revenue(
        self, *, date_from: date | None, date_to: date | None, group: RevenueGroup
    ) -> RevenueOut:
        start, end = self._range(date_from, date_to)
        found = {
            p.bucket: p
            for p in self._insights.revenue(
                date_from=start, date_to=end, group=group, tz=self._tz_name
            )
        }
        points: list[RevenuePoint] = []
        day = bucket_start(start, group)
        last = bucket_start(end, group)
        while day <= last:
            points.append(found.get(day) or RevenuePoint(bucket=day))
            day = next_bucket(day, group)
        collected = sum((_money(p.collected) for p in points), _ZERO)
        refunded = sum((_money(p.refunded) for p in points), _ZERO)
        return RevenueOut(
            date_from=start,
            date_to=end,
            group=group,
            timezone=self._tz_name,
            totals=RevenueTotals(
                collected=collected,
                refunded=refunded,
                net=collected - refunded,
                payments=sum(p.payments for p in points),
                refunds=sum(p.refunds for p in points),
            ),
            points=points,
        )

    # ---- refunds ---------------------------------------------------------------------
    def refunds(
        self,
        *,
        q: str | None,
        date_from: date | None,
        date_to: date | None,
        limit: int,
        offset: int,
    ) -> AdminRefundPage:
        if date_from and date_to and date_from > date_to:
            raise UnprocessableError("The start date must not be after the end date")
        items, total, amount = self._insights.refunds(
            q=q,
            date_from=date_from,
            date_to=date_to,
            tz=self._tz_name,
            limit=limit,
            offset=offset,
        )
        for item in items:
            item.booking_code = rules.booking_code(item.booking_number)
        return AdminRefundPage(
            items=items,
            total=total,
            total_amount=amount.quantize(Decimal("0.01")),
            limit=limit,
            offset=offset,
        )

    # ---- reports ---------------------------------------------------------------------
    def report(
        self, kind: ReportKind, *, date_from: date | None, date_to: date | None, export: bool
    ) -> ReportOut:
        start, end = self._range(date_from, date_to)
        limit = MAX_EXPORT_ROWS if export else PREVIEW_ROWS
        if kind is ReportKind.BOOKINGS:
            raw, total = self._insights.report_bookings(date_from=start, date_to=end, limit=limit)
            rows = [self._booking_row(r) for r in raw]
        elif kind is ReportKind.PAYMENTS:
            raw, total = self._insights.report_payments(
                date_from=start, date_to=end, tz=self._tz_name, limit=limit
            )
            rows = [self._payment_row(r) for r in raw]
        else:
            raw, total = self._insights.report_drivers(date_from=start, date_to=end, limit=limit)
            rows = [self._driver_row(r) for r in raw]
        title, columns = _COLUMNS[kind]
        return ReportOut(
            kind=kind,
            title=title,
            date_from=start,
            date_to=end,
            columns=[ReportColumn(key=k, label=label) for k, label in columns],
            rows=rows,
            total=total,
            truncated=len(rows) < total,
        )

    @staticmethod
    def _text(value: Any) -> str:
        return "" if value is None else str(value)

    def _booking_row(self, r: dict[str, Any]) -> list[str]:
        t = self._text
        return [
            rules.booking_code(int(r["booking_number"])),
            t(r["scheduled_date"]),
            t(r["status"]),
            t(r["customer_name"]),
            t(r["customer_phone"]),
            t(r["service_name"]),
            t(r["package_name"]),
            t(r["vehicle_type"]),
            t(r["city"]),
            t(r["pincode"]),
            t(r["driver_name"]),
            str(_money(r["total_amount"])),
            str(_money(r["paid_amount"])),
            str(_money(r["refunded_amount"])),
            self._local(r["created_at"]),
        ]

    def _payment_row(self, r: dict[str, Any]) -> list[str]:
        t = self._text
        return [
            self._local(r["created_at"]),
            self._local(r["paid_at"]),
            rules.booking_code(int(r["booking_number"])),
            t(r["customer_name"]),
            t(r["kind"]),
            t(r["status"]),
            str(_money(r["amount"])),
            t(r["method"]),
            t(r["reference"]),
            str(_money(r["refunded_amount"])),
        ]

    def _driver_row(self, r: dict[str, Any]) -> list[str]:
        t = self._text
        return [
            t(r["driver_name"]),
            t(r["login_id"]),
            "Yes" if r["is_active"] else "No",
            t(r["jobs_assigned"]),
            t(r["jobs_completed"]),
            str(_money(r["completed_value"])),
        ]

    @staticmethod
    def to_csv(report: ReportOut) -> str:
        """UTF-8 with a byte-order mark so spreadsheets read names and symbols correctly."""
        buffer = io.StringIO()
        writer = csv.writer(buffer, lineterminator="\r\n")
        writer.writerow([c.label for c in report.columns])
        for row in report.rows:
            writer.writerow([csv_safe(cell) for cell in row])
        return "﻿" + buffer.getvalue()
