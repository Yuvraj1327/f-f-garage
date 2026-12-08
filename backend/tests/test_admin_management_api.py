"""Customers, reviews, revenue analytics, refunds, reports and the admin notification feed:
permissions, validation and how the figures are shaped. The SQL behind them is tested on a
real PostgreSQL (supabase/tests/12_admin_management_test.sql)."""

import uuid
from datetime import UTC, date, datetime, timedelta
from decimal import Decimal

import pytest

from app.domain.enums import UserRole
from app.schemas.admin_management import (
    AdminRefundOut,
    AdminReviewOut,
    CustomerSummary,
    RevenuePoint,
    ReviewStatus,
)
from app.schemas.tracking import NotificationKind, NotificationRecord
from tests.fakes import make_profile
from tests.phase3_support import NOW, Ctx, ctx, headers_for  # noqa: F401
from tests.test_assignments_api import Work
from tests.test_bookings_api import API

TODAY = NOW.date()  # Monday 19 Oct 2026


@pytest.fixture
def w(ctx: Ctx) -> Work:  # noqa: F811
    return Work(ctx)


def customer_row(name: str, **over) -> CustomerSummary:
    base = {
        "id": uuid.uuid4(),
        "full_name": name,
        "email": f"{name.lower().replace(' ', '.')}@example.com",
        "phone": "+919800000000",
        "is_active": True,
        "created_at": datetime(2026, 1, 1, tzinfo=UTC),
        "bookings_count": 0,
        "completed_count": 0,
        "total_spent": Decimal("0.00"),
    }
    return CustomerSummary(**{**base, **over})


def adm(ctx: Ctx, path: str, params=None):  # noqa: F811
    return ctx.client.get(f"{API}{path}", headers=ctx.as_admin, params=params)


def complete(w: Work, booking_id: str) -> None:
    w.assign(booking_id, w.d1)
    for step in ("on_the_way", "in_progress", "completed"):
        assert w.step(booking_id, step).status_code == 200


# ---- permissions ---------------------------------------------------------------------------
ADMIN_GETS = [
    "/admin/customers",
    f"/admin/customers/{uuid.uuid4()}",
    "/admin/reviews",
    "/admin/reviews/summary",
    "/admin/analytics/revenue",
    "/admin/refunds",
    "/admin/reports/bookings",
    "/admin/reports/bookings/export",
    "/admin/notifications",
    "/admin/notifications/unread-count",
]


@pytest.mark.parametrize("path", ADMIN_GETS)
def test_admin_endpoints_need_an_admin(ctx: Ctx, path: str) -> None:  # noqa: F811
    assert ctx.client.get(f"{API}{path}").status_code == 401
    assert ctx.client.get(f"{API}{path}", headers=ctx.as_customer).status_code == 403
    assert ctx.client.get(f"{API}{path}", headers=ctx.as_driver).status_code == 403


def test_a_disabled_admin_is_refused(ctx: Ctx) -> None:  # noqa: F811
    gone = ctx.profiles.add(make_profile(UserRole.ADMIN, is_active=False))
    assert ctx.client.get(f"{API}/admin/customers", headers=headers_for(gone)).status_code == 403


# ---- customers -----------------------------------------------------------------------------
def test_customers_are_paged_and_searched(ctx: Ctx) -> None:  # noqa: F811
    ctx.insights.customer_rows = [
        customer_row("Asha Rao", bookings_count=3, total_spent=Decimal("1500.00")),
        customer_row("Bimal Das", is_active=False),
        customer_row("Chitra Iyer", bookings_count=1),
    ]
    r = adm(ctx, "/admin/customers", {"limit": 2})
    body = r.json()
    assert (body["total"], len(body["items"]), body["limit"], body["offset"]) == (3, 2, 2, 0)

    found = adm(ctx, "/admin/customers", {"q": "bimal"})
    assert [c["full_name"] for c in found.json()["items"]] == ["Bimal Das"]

    inactive = adm(ctx, "/admin/customers", {"active": False})
    assert [c["full_name"] for c in inactive.json()["items"]] == ["Bimal Das"]

    booked = adm(ctx, "/admin/customers", {"has_bookings": True, "sort": "bookings"})
    assert [c["full_name"] for c in booked.json()["items"]] == ["Asha Rao", "Chitra Iyer"]
    assert booked.json()["items"][0]["total_spent"] == "1500.00"


@pytest.mark.parametrize(
    "params",
    [{"sort": "random"}, {"limit": 0}, {"limit": 101}, {"offset": -1}, {"q": "x" * 61}],
)
def test_customer_list_rejects_bad_parameters(ctx: Ctx, params) -> None:  # noqa: F811
    r = adm(ctx, "/admin/customers", params)
    assert r.status_code == 422


def test_a_customer_comes_with_their_latest_bookings(w: Work) -> None:
    b = w.paid()
    w.ctx.insights.customer_rows = [
        customer_row("Test User", id=w.ctx.customer.id, bookings_count=1)
    ]
    r = w.client.get(f"{API}/admin/customers/{w.ctx.customer.id}", headers=w.admin)
    assert r.status_code == 200, r.text
    body = r.json()
    assert body["customer"]["full_name"] == "Test User"
    assert body["recent_limit"] == 10
    [brief] = body["recent_bookings"]
    assert brief["id"] == b["id"]
    assert brief["booking_code"] == b["booking_code"]
    assert brief["status"] == "confirmed"


def test_an_unknown_customer_is_not_found(ctx: Ctx) -> None:  # noqa: F811
    r = ctx.client.get(f"{API}/admin/customers/{uuid.uuid4()}", headers=ctx.as_admin)
    assert r.status_code == 404


def test_a_database_failure_is_reported_not_hidden(ctx: Ctx) -> None:  # noqa: F811
    ctx.insights.fail = True
    r = adm(ctx, "/admin/customers")
    assert r.status_code == 503


# ---- reviews: the customer side ------------------------------------------------------------
def review_url(booking_id: str) -> str:
    return f"{API}/bookings/{booking_id}/review"


def test_a_booking_that_is_not_completed_cannot_be_reviewed(w: Work) -> None:
    b = w.paid()
    state = w.client.get(review_url(b["id"]), headers=w.cust).json()
    assert state == {"can_review": False, "review": None}
    r = w.client.post(review_url(b["id"]), headers=w.cust, json={"rating": 5})
    assert r.status_code == 409
    assert w.ctx.reviews.by_booking == {}


def test_a_customer_reviews_a_completed_booking_once(w: Work) -> None:
    b = w.paid()
    complete(w, b["id"])
    assert w.client.get(review_url(b["id"]), headers=w.cust).json()["can_review"] is True

    r = w.client.post(
        review_url(b["id"]), headers=w.cust, json={"rating": 4, "comment": "  Sparkling clean  "}
    )
    assert r.status_code == 201, r.text
    assert r.json()["rating"] == 4
    assert r.json()["comment"] == "Sparkling clean"
    assert r.json()["status"] == "published"

    state = w.client.get(review_url(b["id"]), headers=w.cust).json()
    assert state["can_review"] is False
    assert state["review"]["rating"] == 4

    again = w.client.post(review_url(b["id"]), headers=w.cust, json={"rating": 1})
    assert again.status_code == 409
    assert w.ctx.reviews.by_booking[uuid.UUID(b["id"])].rating == 4


def test_a_blank_comment_is_stored_as_nothing(w: Work) -> None:
    b = w.paid()
    complete(w, b["id"])
    r = w.client.post(review_url(b["id"]), headers=w.cust, json={"rating": 5, "comment": "   "})
    assert r.status_code == 201
    assert r.json()["comment"] is None


@pytest.mark.parametrize(
    "body",
    [
        {"rating": 0},
        {"rating": 6},
        {"rating": "five"},
        {},
        {"rating": 5, "extra": 1},
        {"rating": 5, "comment": "x" * 1001},
    ],
)
def test_a_review_must_be_valid(w: Work, body) -> None:
    b = w.paid()
    complete(w, b["id"])
    assert w.client.post(review_url(b["id"]), headers=w.cust, json=body).status_code == 422
    assert w.ctx.reviews.by_booking == {}


def test_someone_elses_booking_looks_like_it_does_not_exist(w: Work) -> None:
    b = w.paid()
    complete(w, b["id"])
    other = w.ctx.profiles.add(make_profile(UserRole.CUSTOMER))
    theirs = headers_for(other)
    assert w.client.get(review_url(b["id"]), headers=theirs).status_code == 404
    assert w.client.post(review_url(b["id"]), headers=theirs, json={"rating": 5}).status_code == 404
    assert w.client.get(review_url(str(uuid.uuid4())), headers=w.cust).status_code == 404


def test_admins_and_drivers_cannot_write_reviews(w: Work) -> None:
    b = w.paid()
    complete(w, b["id"])
    for headers in (w.admin, w.d1_headers):
        assert (
            w.client.post(review_url(b["id"]), headers=headers, json={"rating": 5}).status_code
            == 403
        )


# ---- reviews: the admin side ---------------------------------------------------------------
def admin_review(
    rating: int, comment: str | None, status=ReviewStatus.PUBLISHED, days=0
) -> AdminReviewOut:
    return AdminReviewOut(
        id=uuid.uuid4(),
        booking_id=uuid.uuid4(),
        booking_number=100 + rating,
        customer_id=uuid.uuid4(),
        customer_name="Asha Rao",
        service_name="General Service",
        package_name="Basic",
        rating=rating,
        comment=comment,
        status=status,
        created_at=datetime(2026, 10, 1, tzinfo=UTC) + timedelta(days=days),
    )


def test_admin_lists_reviews_with_filters_and_booking_codes(ctx: Ctx) -> None:  # noqa: F811
    ctx.insights.review_rows = [
        admin_review(5, "Great", days=0),
        admin_review(2, "Late", ReviewStatus.HIDDEN, days=1),
        admin_review(5, None, days=2),
    ]
    page = adm(ctx, "/admin/reviews").json()
    assert page["total"] == 3
    assert page["items"][0]["booking_code"] == "FF-000105"
    assert [i["created_at"][:10] for i in page["items"]] == [
        "2026-10-03",
        "2026-10-02",
        "2026-10-01",
    ]

    hidden = adm(ctx, "/admin/reviews", {"status": "hidden"})
    assert [i["comment"] for i in hidden.json()["items"]] == ["Late"]
    five = adm(ctx, "/admin/reviews", {"rating": 5})
    assert five.json()["total"] == 2
    assert adm(ctx, "/admin/reviews", {"rating": 9}).status_code == 422
    assert adm(ctx, "/admin/reviews", {"status": "x"}).status_code == 422


def test_review_summary_averages_published_reviews_only(ctx: Ctx) -> None:  # noqa: F811
    empty = adm(ctx, "/admin/reviews/summary").json()
    assert empty["total"] == 0
    assert empty["average_rating"] is None
    assert empty["by_rating"] == {str(i): 0 for i in range(1, 6)}

    ctx.insights.review_rows = [
        admin_review(5, "a"),
        admin_review(3, "b"),
        admin_review(1, "c", ReviewStatus.HIDDEN),
    ]
    body = adm(ctx, "/admin/reviews/summary").json()
    assert (body["total"], body["published"], body["hidden"]) == (3, 2, 1)
    assert Decimal(body["average_rating"]) == Decimal("4.00")
    assert body["by_rating"]["1"] == 1


def test_admin_hides_and_republishes_a_review(w: Work) -> None:
    b = w.paid()
    complete(w, b["id"])
    review = w.client.post(review_url(b["id"]), headers=w.cust, json={"rating": 1}).json()
    url = f"{API}/admin/reviews/{review['id']}"

    hidden = w.client.patch(url, headers=w.admin, json={"status": "hidden"})
    assert hidden.status_code == 200, hidden.text
    assert hidden.json()["status"] == "hidden"
    assert hidden.json()["moderated_at"] is not None
    assert w.client.get(review_url(b["id"]), headers=w.cust).json()["review"]["status"] == "hidden"

    shown = w.client.patch(url, headers=w.admin, json={"status": "published"})
    assert shown.json()["status"] == "published"


def test_moderation_validates_and_is_admin_only(w: Work) -> None:
    url = f"{API}/admin/reviews/{uuid.uuid4()}"
    assert w.client.patch(url, headers=w.admin, json={"status": "hidden"}).status_code == 404
    assert w.client.patch(url, headers=w.admin, json={"status": "deleted"}).status_code == 422
    assert w.client.patch(url, headers=w.admin, json={}).status_code == 422
    assert w.client.patch(url, headers=w.cust, json={"status": "hidden"}).status_code == 403
    assert w.client.patch(url, json={"status": "hidden"}).status_code == 401


# ---- revenue analytics ---------------------------------------------------------------------
def point(day: date, collected: str, refunded: str = "0", payments: int = 1, refunds: int = 0):
    return RevenuePoint(
        bucket=day,
        collected=Decimal(collected),
        refunded=Decimal(refunded),
        payments=payments,
        refunds=refunds,
    )


def revenue(ctx: Ctx, **params):  # noqa: F811
    return adm(ctx, "/admin/analytics/revenue", params)


def test_revenue_defaults_to_the_last_30_days_and_fills_empty_days(ctx: Ctx) -> None:  # noqa: F811
    ctx.insights.revenue_rows = [point(date(2026, 10, 17), "500.00"), point(TODAY, "250.50", "50")]
    body = revenue(ctx).json()
    assert (body["date_from"], body["date_to"], body["group"]) == (
        "2026-09-20",
        "2026-10-19",
        "day",
    )
    assert body["timezone"] == "Asia/Kolkata"
    assert len(body["points"]) == 30
    assert body["points"][0] == {
        "bucket": "2026-09-20",
        "collected": "0.00",
        "refunded": "0.00",
        "payments": 0,
        "refunds": 0,
        "net": "0.00",
    }
    assert body["points"][-1]["net"] == "200.50"
    assert body["totals"] == {
        "collected": "750.50",
        "refunded": "50.00",
        "net": "700.50",
        "payments": 2,
        "refunds": 0,
    }


def test_revenue_by_week_uses_mondays(ctx: Ctx) -> None:  # noqa: F811
    # 14 Oct 2026 is a Wednesday; its week starts Monday 12 Oct.
    ctx.insights.revenue_rows = [
        point(date(2026, 10, 12), "100.00"),
        point(date(2026, 10, 19), "40.00"),
    ]
    body = revenue(ctx, **{"from": "2026-10-14", "to": "2026-10-19", "group": "week"}).json()
    assert [p["bucket"] for p in body["points"]] == ["2026-10-12", "2026-10-19"]
    assert body["totals"]["collected"] == "140.00"
    assert ctx.insights.calls[-1][3].value == "week"


def test_revenue_by_month_steps_over_year_ends(ctx: Ctx) -> None:  # noqa: F811
    body = revenue(ctx, **{"from": "2026-11-15", "to": "2027-02-02", "group": "month"}).json()
    assert [p["bucket"] for p in body["points"]] == [
        "2026-11-01",
        "2026-12-01",
        "2027-01-01",
        "2027-02-01",
    ]
    assert body["totals"]["net"] == "0.00"


def test_revenue_with_nothing_is_all_zeros(ctx: Ctx) -> None:  # noqa: F811
    body = revenue(ctx, **{"from": "2026-10-19", "to": "2026-10-19"}).json()
    assert len(body["points"]) == 1
    assert body["totals"] == {
        "collected": "0.00",
        "refunded": "0.00",
        "net": "0.00",
        "payments": 0,
        "refunds": 0,
    }


def test_revenue_net_can_be_negative_when_refunds_exceed_collections(ctx: Ctx) -> None:  # noqa: F811
    ctx.insights.revenue_rows = [point(TODAY, "0", "300.00", payments=0, refunds=1)]
    body = revenue(ctx, **{"from": str(TODAY), "to": str(TODAY)}).json()
    assert body["totals"]["net"] == "-300.00"


@pytest.mark.parametrize(
    "params",
    [
        {"from": "2026-10-20", "to": "2026-10-19"},
        {"from": "2025-01-01", "to": "2026-10-19"},
        {"group": "year"},
        {"from": "not-a-date"},
    ],
)
def test_revenue_rejects_bad_ranges(ctx: Ctx, params) -> None:  # noqa: F811
    assert revenue(ctx, **params).status_code == 422


def test_a_year_is_the_longest_range(ctx: Ctx) -> None:  # noqa: F811
    assert revenue(ctx, **{"from": "2025-10-18", "to": "2026-10-19"}).status_code == 422
    ok = revenue(ctx, **{"from": "2025-10-19", "to": "2026-10-19"})
    assert ok.status_code == 200
    assert len(ok.json()["points"]) == 366


# ---- refunds -------------------------------------------------------------------------------
def refund(amount: str, name: str, days: int, number: int = 7) -> AdminRefundOut:
    return AdminRefundOut(
        id=uuid.uuid4(),
        payment_id=uuid.uuid4(),
        booking_id=uuid.uuid4(),
        booking_number=number,
        customer_id=uuid.uuid4(),
        customer_name=name,
        amount=Decimal(amount),
        note="Customer cancelled",
        recorded_by_name="Admin",
        created_at=datetime(2026, 10, 1, 12, tzinfo=UTC) + timedelta(days=days),
        payment_amount=Decimal("500.00"),
        payment_status="successful",
        payment_method="upi",
        payment_reference="pay_abc",
        refunded_on_payment=Decimal(amount),
        coverage="partial",
    )


def test_refunds_show_booking_payment_and_status(ctx: Ctx) -> None:  # noqa: F811
    ctx.insights.refund_rows = [
        refund("100.00", "Asha Rao", 0),
        refund("500.00", "Bimal Das", 3, 12),
    ]
    body = adm(ctx, "/admin/refunds").json()
    assert body["total"] == 2
    assert body["total_amount"] == "600.00"
    first = body["items"][0]
    assert first["customer_name"] == "Bimal Das"
    assert first["booking_code"] == "FF-000012"
    assert first["payment_reference"] == "pay_abc"
    assert first["coverage"] == "partial"
    assert first["note"] == "Customer cancelled"


def test_refunds_filter_by_search_and_date(ctx: Ctx) -> None:  # noqa: F811
    ctx.insights.refund_rows = [refund("100.00", "Asha Rao", 0), refund("500.00", "Bimal Das", 3)]
    by_name = adm(ctx, "/admin/refunds", {"q": "asha"}).json()
    assert [i["customer_name"] for i in by_name["items"]] == ["Asha Rao"]
    assert by_name["total_amount"] == "100.00"
    late = adm(ctx, "/admin/refunds", {"from": "2026-10-03"}).json()
    assert [i["customer_name"] for i in late["items"]] == ["Bimal Das"]
    paged = adm(ctx, "/admin/refunds", {"limit": 1, "offset": 1}).json()
    assert (paged["total"], len(paged["items"]), paged["total_amount"]) == (2, 1, "600.00")


def test_no_refunds_is_an_honest_empty_page(ctx: Ctx) -> None:  # noqa: F811
    body = adm(ctx, "/admin/refunds").json()
    assert body == {"items": [], "total": 0, "total_amount": "0.00", "limit": 25, "offset": 0}


def test_refund_dates_must_be_in_order(ctx: Ctx) -> None:  # noqa: F811
    r = adm(ctx, "/admin/refunds", {"from": "2026-10-10", "to": "2026-10-01"})
    assert r.status_code == 422


# ---- reports -------------------------------------------------------------------------------
def booking_report_row(number: int, name: str = "Asha Rao", phone: str = "+919800000000") -> dict:
    return {
        "booking_number": number,
        "scheduled_date": "2026-10-20",
        "status": "completed",
        "customer_name": name,
        "customer_phone": phone,
        "service_name": "General Service",
        "package_name": "Basic",
        "vehicle_type": "scooter",
        "city": "Pune",
        "pincode": "411001",
        "driver_name": None,
        "total_amount": "499",
        "paid_amount": "499.00",
        "refunded_amount": 0,
        "created_at": "2026-10-18T09:30:00+00:00",
    }


def test_booking_report_preview_has_columns_and_formatted_rows(ctx: Ctx) -> None:  # noqa: F811
    ctx.insights.report_rows["bookings"] = [booking_report_row(42)]
    r = adm(ctx, "/admin/reports/bookings", {"from": "2026-10-01", "to": "2026-10-31"})
    assert r.status_code == 200, r.text
    body = r.json()
    assert body["kind"] == "bookings"
    assert [c["label"] for c in body["columns"]][:3] == ["Booking", "Scheduled date", "Status"]
    assert body["total"] == 1 and body["truncated"] is False
    row = body["rows"][0]
    assert len(row) == len(body["columns"])
    assert row[0] == "FF-000042"
    assert row[10] == ""  # no driver
    assert row[11:14] == ["499.00", "499.00", "0.00"]
    assert row[14] == "2026-10-18 15:00"  # business time, not UTC


def test_payment_and_driver_reports(ctx: Ctx) -> None:  # noqa: F811
    ctx.insights.report_rows["payments"] = [
        {
            "created_at": "2026-10-18T09:30:00+00:00",
            "paid_at": None,
            "booking_number": 5,
            "customer_name": "Asha Rao",
            "kind": "advance",
            "status": "failed",
            "amount": "100",
            "method": None,
            "reference": None,
            "refunded_amount": "0",
        }
    ]
    ctx.insights.report_rows["drivers"] = [
        {
            "driver_name": "Ravi",
            "login_id": "ravi01",
            "is_active": True,
            "jobs_assigned": 4,
            "jobs_completed": 3,
            "completed_value": "1497",
        }
    ]
    pay = adm(ctx, "/admin/reports/payments").json()
    assert pay["rows"] == [
        [
            "2026-10-18 15:00",
            "",
            "FF-000005",
            "Asha Rao",
            "advance",
            "failed",
            "100.00",
            "",
            "",
            "0.00",
        ]
    ]
    drv = adm(ctx, "/admin/reports/drivers").json()
    assert drv["rows"] == [["Ravi", "ravi01", "Yes", "4", "3", "1497.00"]]


def test_an_empty_report_is_empty_not_missing(ctx: Ctx) -> None:  # noqa: F811
    body = adm(ctx, "/admin/reports/bookings").json()
    assert body["rows"] == [] and body["total"] == 0 and body["truncated"] is False
    assert len(body["columns"]) == 15


def test_a_preview_is_capped_and_says_so(ctx: Ctx) -> None:  # noqa: F811
    ctx.insights.report_rows["bookings"] = [booking_report_row(n) for n in range(1, 61)]
    body = adm(ctx, "/admin/reports/bookings").json()
    assert len(body["rows"]) == 50
    assert body["total"] == 60 and body["truncated"] is True
    export = adm(ctx, "/admin/reports/bookings/export")
    assert export.headers["x-report-total"] == "60"
    assert export.headers["x-report-truncated"] == "false"
    assert len(export.text.strip().splitlines()) == 61  # header + every row


def test_csv_export_is_a_download_with_a_header_row(ctx: Ctx) -> None:  # noqa: F811
    ctx.insights.report_rows["bookings"] = [booking_report_row(1, name='Asha, "Ace" Rao')]
    r = adm(ctx, "/admin/reports/bookings/export", {"from": "2026-10-01", "to": "2026-10-31"})
    assert r.status_code == 200
    assert r.headers["content-type"].startswith("text/csv")
    assert r.headers["content-disposition"] == (
        'attachment; filename="ff-bookings-2026-10-01-to-2026-10-31.csv"'
    )
    assert r.headers["cache-control"] == "no-store"
    assert r.content.startswith(b"\xef\xbb\xbf")  # UTF-8 byte-order mark for spreadsheets
    lines = r.content.decode("utf-8-sig").splitlines()
    assert lines[0].startswith("Booking,Scheduled date,Status,Customer")
    assert '"Asha, ""Ace"" Rao"' in lines[1]


def test_csv_cells_cannot_run_as_spreadsheet_formulas(ctx: Ctx) -> None:  # noqa: F811
    ctx.insights.report_rows["bookings"] = [
        booking_report_row(1, name='=HYPERLINK("http://x")', phone="+919800000000")
    ]
    text = adm(ctx, "/admin/reports/bookings/export").content.decode("utf-8-sig")
    assert "'=HYPERLINK" in text
    assert ",=HYPERLINK" not in text


def test_the_export_says_when_it_was_cut_short(ctx: Ctx) -> None:  # noqa: F811
    ctx.insights.report_rows["drivers"] = [
        {
            "driver_name": f"D{n}",
            "login_id": f"d{n}",
            "is_active": True,
            "jobs_assigned": 0,
            "jobs_completed": 0,
            "completed_value": 0,
        }
        for n in range(5003)
    ]
    r = adm(ctx, "/admin/reports/drivers/export")
    assert r.headers["x-report-total"] == "5003"
    assert r.headers["x-report-truncated"] == "true"
    assert len(r.content.decode("utf-8-sig").splitlines()) == 5001


@pytest.mark.parametrize("path", ["/admin/reports/unknown", "/admin/reports/unknown/export"])
def test_unknown_reports_are_rejected(ctx: Ctx, path) -> None:  # noqa: F811
    assert ctx.client.get(f"{API}{path}", headers=ctx.as_admin).status_code == 422


def test_report_ranges_are_validated(ctx: Ctx) -> None:  # noqa: F811
    for params in ({"from": "2026-10-20", "to": "2026-10-01"}, {"from": "2020-01-01"}):
        for suffix in ("", "/export"):
            r = ctx.client.get(
                f"{API}/admin/reports/payments{suffix}", headers=ctx.as_admin, params=params
            )
            assert r.status_code == 422


# ---- admin notifications -------------------------------------------------------------------
def note(user_id, kind, title, **over) -> NotificationRecord:
    return NotificationRecord(
        id=uuid.uuid4(),
        user_id=user_id,
        kind=kind,
        title=title,
        body=over.pop("body", "Details"),
        created_at=datetime.now(UTC),
        **over,
    )


def test_each_admin_has_their_own_feed(ctx: Ctx) -> None:  # noqa: F811
    other = ctx.profiles.add(make_profile(UserRole.ADMIN))
    ctx.tracking.notes += [
        note(
            ctx.admin.id, NotificationKind.ADMIN_BOOKING_PAID, "New booking paid", booking_number=9
        ),
        note(ctx.admin.id, NotificationKind.ADMIN_REVIEW_RECEIVED, "New review"),
        note(other.id, NotificationKind.ADMIN_PAYMENT_REVIEW, "Payment needs review"),
        note(ctx.customer.id, NotificationKind.BOOKING_CONFIRMED, "Booking confirmed"),
    ]
    mine = adm(ctx, "/admin/notifications").json()
    assert mine["total"] == 2 and mine["unread"] == 2
    assert [n["title"] for n in mine["items"]] == ["New review", "New booking paid"]
    assert mine["items"][1]["booking_code"] == "FF-000009"
    assert mine["items"][1]["kind"] == "admin_booking_paid"
    assert adm(ctx, "/admin/notifications/unread-count").json() == {"unread": 2}

    # The customer's own feed is untouched by admin rows, and the admin cannot see theirs.
    cust = ctx.client.get(f"{API}/notifications", headers=ctx.as_customer).json()
    assert [n["title"] for n in cust["items"]] == ["Booking confirmed"]


def test_marking_read_only_touches_the_callers_rows(ctx: Ctx) -> None:  # noqa: F811
    other = ctx.profiles.add(make_profile(UserRole.ADMIN))
    mine = note(ctx.admin.id, NotificationKind.ADMIN_BOOKING_PAID, "Mine")
    theirs = note(other.id, NotificationKind.ADMIN_BOOKING_PAID, "Theirs")
    ctx.tracking.notes += [mine, theirs]

    r = ctx.client.post(
        f"{API}/admin/notifications/read",
        headers=ctx.as_admin,
        json={"ids": [str(mine.id), str(theirs.id)]},
    )
    assert r.json() == {"updated": 1, "unread": 0}
    assert theirs.read_at is None
    unread = adm(ctx, "/admin/notifications", {"unread_only": True}).json()
    assert unread["items"] == [] and unread["total"] == 0
    # Safe to repeat.
    again = ctx.client.post(f"{API}/admin/notifications/read", headers=ctx.as_admin, json={})
    assert again.json() == {"updated": 0, "unread": 0}


def test_customers_and_drivers_cannot_use_the_admin_feed(ctx: Ctx) -> None:  # noqa: F811
    for headers in (ctx.as_customer, ctx.as_driver):
        assert (
            ctx.client.post(f"{API}/admin/notifications/read", headers=headers, json={}).status_code
            == 403
        )
