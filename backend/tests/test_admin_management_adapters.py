"""The Supabase adapters behind customers, reviews, revenue, refunds and reports: which SQL
function or table they call, with what, and how they read the answer."""

import uuid
from datetime import date
from decimal import Decimal

import pytest
from postgrest.exceptions import APIError

from app.core.errors import ConflictError, ServiceUnavailableError
from app.db.admin_management_repository import (
    SupabaseAdminInsightsRepository,
    SupabaseReviewRepository,
)
from app.schemas.admin_management import CustomerSort, RevenueGroup, ReviewStatus
from tests.test_dashboard_api import RpcClient

D = date(2026, 10, 1)


def repo(rows) -> tuple[SupabaseAdminInsightsRepository, RpcClient]:
    client = RpcClient(rows)
    return SupabaseAdminInsightsRepository(client), client


def customer_row(**over) -> dict:
    return {
        "id": str(uuid.uuid4()),
        "full_name": "Asha Rao",
        "email": "asha@example.com",
        "phone": "+919800000000",
        "is_active": True,
        "created_at": "2026-01-01T00:00:00+00:00",
        "bookings_count": 2,
        "completed_count": 1,
        "total_spent": "900.00",
        "last_booking_at": None,
        "total_count": 41,
        **over,
    }


def test_customers_call_the_sql_function_with_every_filter() -> None:
    adapter, client = repo([customer_row(), customer_row(full_name=None)])
    customer = uuid.uuid4()
    items, total = adapter.customers(
        q="asha",
        active=True,
        has_bookings=False,
        sort=CustomerSort.SPENT,
        customer_id=customer,
        limit=10,
        offset=20,
    )
    assert client.tables == ["rpc:admin_customer_list"]
    assert client.params == {
        "p_q": "asha",
        "p_active": True,
        "p_has_bookings": False,
        "p_sort": "spent",
        "p_id": str(customer),
        "p_limit": 10,
        "p_offset": 20,
    }
    assert total == 41
    assert items[0].total_spent == Decimal("900.00")
    assert items[1].full_name is None


def test_an_empty_page_has_a_zero_total() -> None:
    adapter, _ = repo([])
    items, total = adapter.customers(
        q=None, active=None, has_bookings=None, sort=CustomerSort.NEWEST,
        customer_id=None, limit=25, offset=0,
    )  # fmt: skip
    assert (items, total) == ([], 0)


def test_reviews_pass_filters_and_read_the_total() -> None:
    row = {
        "id": str(uuid.uuid4()), "booking_id": str(uuid.uuid4()), "booking_number": 7,
        "customer_id": str(uuid.uuid4()), "customer_name": "Asha", "service_name": "S",
        "package_name": "P", "rating": 5, "comment": None, "status": "hidden",
        "created_at": "2026-10-01T00:00:00+00:00", "moderated_at": None, "total_count": 3,
    }  # fmt: skip
    adapter, client = repo([row])
    items, total = adapter.reviews(status=ReviewStatus.HIDDEN, rating=5, q=None, limit=5, offset=0)
    assert client.tables == ["rpc:admin_review_list"]
    assert client.params["p_status"] == "hidden" and client.params["p_rating"] == 5
    assert total == 3 and items[0].status is ReviewStatus.HIDDEN


def test_review_summary_fills_every_star_and_handles_no_reviews() -> None:
    adapter, client = repo(
        [
            {
                "total": 3,
                "published": 2,
                "hidden": 1,
                "average_rating": "4.50",
                "by_rating": {"5": 2, "1": 1},
            }
        ]
    )
    summary = adapter.review_summary()
    assert client.tables == ["rpc:admin_review_summary"]
    assert summary.by_rating == {1: 1, 2: 0, 3: 0, 4: 0, 5: 2}
    assert summary.average_rating == Decimal("4.50")

    empty, _ = repo(
        [{"total": 0, "published": 0, "hidden": 0, "average_rating": None, "by_rating": {}}]
    )
    assert empty.review_summary().average_rating is None
    nothing, _ = repo([])
    assert nothing.review_summary().total == 0


def test_revenue_sends_dates_group_and_zone() -> None:
    adapter, client = repo(
        [
            {
                "bucket": "2026-10-01",
                "collected": "100.00",
                "refunded": "10.00",
                "payments": 2,
                "refunds": 1,
            }
        ]
    )
    [point] = adapter.revenue(
        date_from=D, date_to=date(2026, 10, 31), group=RevenueGroup.WEEK, tz="Asia/Kolkata"
    )
    assert client.tables == ["rpc:admin_revenue_series"]
    assert client.params == {
        "p_from": "2026-10-01", "p_to": "2026-10-31", "p_group": "week", "p_tz": "Asia/Kolkata",
    }  # fmt: skip
    assert (point.collected, point.refunded, point.net) == (
        Decimal("100.00"),
        Decimal("10.00"),
        Decimal("90.00"),
    )


def test_refunds_read_the_page_total_and_the_amount() -> None:
    row = {
        "id": str(uuid.uuid4()), "payment_id": str(uuid.uuid4()), "booking_id": str(uuid.uuid4()),
        "booking_number": 7, "customer_id": str(uuid.uuid4()), "customer_name": "Asha",
        "amount": "100.00", "note": None, "recorded_by_name": None,
        "created_at": "2026-10-01T00:00:00+00:00", "payment_amount": "500.00",
        "payment_status": "successful", "payment_method": "upi", "payment_reference": "pay_1",
        "refunded_on_payment": "100.00", "coverage": "partial", "total_count": 9,
        "total_amount": "950.00",
    }  # fmt: skip
    adapter, client = repo([row])
    items, total, amount = adapter.refunds(
        q="FF-7", date_from=D, date_to=None, tz="Asia/Kolkata", limit=25, offset=0
    )
    assert client.tables == ["rpc:admin_refund_list"]
    assert client.params["p_q"] == "FF-7"
    assert client.params["p_from"] == "2026-10-01" and client.params["p_to"] is None
    assert (total, amount, items[0].coverage) == (9, Decimal("950.00"), "partial")
    none, _ = repo([])
    assert none.refunds(q=None, date_from=None, date_to=None, tz="UTC", limit=1, offset=0) == (
        [],
        0,
        Decimal("0"),
    )


def test_reports_drop_the_count_column_and_keep_the_total() -> None:
    adapter, client = repo([{"driver_name": "Ravi", "total_count": 12}])
    rows, total = adapter.report_drivers(date_from=D, date_to=D, limit=50)
    assert client.tables == ["rpc:admin_report_drivers"]
    assert client.params == {"p_from": "2026-10-01", "p_to": "2026-10-01", "p_limit": 50}
    assert rows == [{"driver_name": "Ravi"}] and total == 12

    adapter, client = repo([])
    adapter.report_bookings(date_from=D, date_to=D, limit=5)
    adapter.report_payments(date_from=D, date_to=D, tz="Asia/Kolkata", limit=5)
    assert client.tables == ["rpc:admin_report_bookings", "rpc:admin_report_payments"]
    assert client.params["p_tz"] == "Asia/Kolkata"


def test_a_database_error_is_unavailable() -> None:
    adapter, _ = repo(APIError({"message": "boom", "code": "XX000"}))
    with pytest.raises(ServiceUnavailableError):
        adapter.review_summary()


# ---- the reviews table -------------------------------------------------------------------------
def review_row(**over) -> dict:
    return {
        "id": str(uuid.uuid4()), "booking_id": str(uuid.uuid4()), "rating": 4, "comment": "Nice",
        "status": "published", "created_at": "2026-10-01T00:00:00+00:00", **over,
    }  # fmt: skip


def test_creating_a_review_inserts_into_the_reviews_table() -> None:
    row = review_row()
    client = RpcClient([row])
    booking, customer = uuid.UUID(row["booking_id"]), uuid.uuid4()
    review = SupabaseReviewRepository(client).create(
        booking_id=booking, customer_id=customer, rating=4, comment="Nice"
    )
    assert client.tables == ["reviews"]
    assert client.query.calls == [
        (
            "insert",
            (
                {
                    "booking_id": str(booking),
                    "customer_id": str(customer),
                    "rating": 4,
                    "comment": "Nice",
                },
            ),
            {},
        )
    ]
    assert review.rating == 4


def test_a_second_review_is_a_clear_conflict() -> None:
    client = RpcClient(APIError({"message": "duplicate key", "code": "23505"}))
    with pytest.raises(ConflictError) as caught:
        SupabaseReviewRepository(client).create(
            booking_id=uuid.uuid4(), customer_id=uuid.uuid4(), rating=5, comment=None
        )
    assert caught.value.detail == "This booking has already been reviewed"


def test_get_for_booking_returns_none_without_a_row() -> None:
    assert SupabaseReviewRepository(RpcClient([])).get_for_booking(uuid.uuid4()) is None
    row = review_row()
    found = SupabaseReviewRepository(RpcClient([row])).get_for_booking(uuid.UUID(row["booking_id"]))
    assert found is not None and found.comment == "Nice"


def test_moderation_records_who_and_when() -> None:
    row = {"id": str(uuid.uuid4()), "status": "hidden", "moderated_at": "2026-10-02T00:00:00+00:00"}
    client = RpcClient([row])
    admin = uuid.uuid4()
    done = SupabaseReviewRepository(client).moderate(
        uuid.UUID(row["id"]), status=ReviewStatus.HIDDEN, admin_id=admin
    )
    assert done is not None and done.status is ReviewStatus.HIDDEN
    (name, (values,), _), (eq, eq_args, _) = client.query.calls
    assert (
        name == "update" and values["status"] == "hidden" and values["moderated_by"] == str(admin)
    )
    assert values["moderated_at"]
    assert (eq, eq_args) == ("eq", ("id", row["id"]))
    assert (
        SupabaseReviewRepository(RpcClient([])).moderate(
            uuid.uuid4(), status=ReviewStatus.PUBLISHED, admin_id=admin
        )
        is None
    )
