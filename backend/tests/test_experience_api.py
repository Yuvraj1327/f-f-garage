"""Customer-app extras: banners, FAQs, saved addresses, maintenance reminders, default
vehicle, usable coupons, vehicle service history and payment history."""

import uuid
from datetime import UTC, datetime, timedelta

import pytest

from tests.phase3_support import Ctx, ctx  # noqa: F401
from tests.test_billing_api import make_coupon, pay
from tests.test_billing_api import pw as pay_world  # noqa: F401
from tests.test_bookings_api import API, other_customer
from tests.test_payments_api import PayWorld
from tests.test_vehicles_api import GOOD as VEHICLE

# The banner and coupon windows are judged on the real clock.
NOW = datetime.now(UTC)

BANNERS = f"{API}/banners"
ADMIN_BANNERS = f"{API}/admin/banners"
FAQS = f"{API}/support/faqs"
ADMIN_FAQS = f"{API}/admin/faqs"
ADDRESSES = f"{API}/addresses"
REMINDERS = f"{API}/reminders"
VEHICLES = f"{API}/vehicles"

ADDRESS = {
    "label": "Home",
    "address_line": "12 MG Road, Near the temple",
    "city": "Bhopal",
    "pincode": "462001",
}


def add_vehicle(c: Ctx, headers=None, **over) -> dict:
    r = c.client.post(VEHICLES, headers=headers or c.as_customer, json={**VEHICLE, **over})
    assert r.status_code == 201, r.text
    return r.json()


# ---- Banners ---------------------------------------------------------------------------


def test_banners_are_empty_until_an_admin_adds_one(ctx: Ctx):  # noqa: F811
    assert ctx.client.get(BANNERS, headers=ctx.as_customer).json() == []


def test_admin_banner_reaches_customers_in_order(ctx: Ctx):  # noqa: F811
    for title, order in (("Second", 2), ("First", 1)):
        r = ctx.client.post(
            ADMIN_BANNERS,
            headers=ctx.as_admin,
            json={"title": title, "display_order": order, "image_url": "https://x.example/a.jpg"},
        )
        assert r.status_code == 201, r.text
    titles = [b["title"] for b in ctx.client.get(BANNERS, headers=ctx.as_customer).json()]
    assert titles == ["First", "Second"]


def test_inactive_and_out_of_window_banners_are_hidden(ctx: Ctx):  # noqa: F811
    past = (NOW - timedelta(days=3)).isoformat()
    earlier = (NOW - timedelta(days=5)).isoformat()
    future = (NOW + timedelta(days=3)).isoformat()
    bodies = [
        {"title": "Off", "is_active": False},
        {"title": "Expired", "starts_at": earlier, "ends_at": past},
        {"title": "Later", "starts_at": future},
        {"title": "Live"},
    ]
    for body in bodies:
        assert ctx.client.post(ADMIN_BANNERS, headers=ctx.as_admin, json=body).status_code == 201
    shown = [b["title"] for b in ctx.client.get(BANNERS, headers=ctx.as_customer).json()]
    assert shown == ["Live"]
    assert len(ctx.client.get(ADMIN_BANNERS, headers=ctx.as_admin).json()) == 4


@pytest.mark.parametrize(
    "body",
    [
        {"title": ""},
        {"title": "x", "image_url": "http://insecure.example/a.jpg"},
        {"title": "x", "destination": "service"},
        {"title": "x", "destination": "elsewhere"},
        {"title": "x", "role": "admin"},
    ],
)
def test_bad_banners_are_refused(ctx: Ctx, body):  # noqa: F811
    assert ctx.client.post(ADMIN_BANNERS, headers=ctx.as_admin, json=body).status_code == 422


def test_only_admins_manage_banners_and_faqs(ctx: Ctx):  # noqa: F811
    for url, body in (
        (ADMIN_BANNERS, {"title": "x"}),
        (ADMIN_FAQS, {"question": "Q?? ", "answer": "A"}),
    ):
        assert ctx.client.post(url, headers=ctx.as_customer, json=body).status_code == 403
        assert ctx.client.post(url, headers=ctx.as_driver, json=body).status_code == 403
        assert ctx.client.get(url, headers=ctx.as_customer).status_code == 403
    assert ctx.client.get(BANNERS).status_code == 401


def test_banner_update_and_delete(ctx: Ctx):  # noqa: F811
    made = ctx.client.post(ADMIN_BANNERS, headers=ctx.as_admin, json={"title": "Old"}).json()
    url = f"{ADMIN_BANNERS}/{made['id']}"
    r = ctx.client.patch(url, headers=ctx.as_admin, json={"title": "New", "is_active": False})
    assert r.json()["title"] == "New"
    assert ctx.client.get(BANNERS, headers=ctx.as_customer).json() == []
    assert ctx.client.delete(url, headers=ctx.as_admin).status_code == 204
    assert ctx.client.delete(url, headers=ctx.as_admin).status_code == 404
    assert ctx.client.patch(url, headers=ctx.as_admin, json={"title": "x"}).status_code == 404


# ---- FAQs ------------------------------------------------------------------------------


def test_faqs_come_from_the_admin_and_hide_inactive_ones(ctx: Ctx):  # noqa: F811
    for q, order, active in (
        ("Where are you?", 2, True),
        ("Hidden question", 1, False),
        ("How?", 0, True),
    ):
        body = {"question": q, "answer": "Answer", "display_order": order, "is_active": active}
        assert ctx.client.post(ADMIN_FAQS, headers=ctx.as_admin, json=body).status_code == 201
    questions = [f["question"] for f in ctx.client.get(FAQS, headers=ctx.as_customer).json()]
    assert questions == ["How?", "Where are you?"]


def test_an_faq_needs_an_answer(ctx: Ctx):  # noqa: F811
    r = ctx.client.post(ADMIN_FAQS, headers=ctx.as_admin, json={"question": "Why?", "answer": "  "})
    assert r.status_code == 422


# ---- Saved addresses -------------------------------------------------------------------


def add_address(c: Ctx, headers=None, **over):
    return c.client.post(ADDRESSES, headers=headers or c.as_customer, json={**ADDRESS, **over})


def test_first_address_is_the_default_and_a_new_default_replaces_it(ctx: Ctx):  # noqa: F811
    first = add_address(ctx).json()
    assert first["is_default"] is True
    second = add_address(ctx, label="Work", is_default=True).json()
    listed = {a["label"]: a for a in ctx.client.get(ADDRESSES, headers=ctx.as_customer).json()}
    assert listed["Home"]["is_default"] is False
    assert listed["Work"]["id"] == second["id"] and listed["Work"]["is_default"] is True


def test_deleting_the_default_address_promotes_another(ctx: Ctx):  # noqa: F811
    first = add_address(ctx).json()
    add_address(ctx, label="Work")
    assert (
        ctx.client.delete(f"{ADDRESSES}/{first['id']}", headers=ctx.as_customer).status_code == 204
    )
    left = ctx.client.get(ADDRESSES, headers=ctx.as_customer).json()
    assert [(a["label"], a["is_default"]) for a in left] == [("Work", True)]


def test_addresses_are_private_to_their_owner(ctx: Ctx):  # noqa: F811
    mine = add_address(ctx).json()
    _, theirs = other_customer(ctx)
    assert ctx.client.get(ADDRESSES, headers=theirs).json() == []
    url = f"{ADDRESSES}/{mine['id']}"
    assert ctx.client.patch(url, headers=theirs, json={"label": "Mine now"}).status_code == 404
    assert ctx.client.delete(url, headers=theirs).status_code == 404
    assert ctx.client.get(ADDRESSES, headers=ctx.as_customer).json()[0]["label"] == "Home"


@pytest.mark.parametrize(
    "over",
    [
        {"pincode": "12345"},
        {"pincode": "012345"},
        {"label": ""},
        {"latitude": "12.5"},
        {"role": "x"},
    ],
)
def test_bad_addresses_are_refused(ctx: Ctx, over):  # noqa: F811
    assert add_address(ctx, **over).status_code == 422


def test_only_customers_have_addresses(ctx: Ctx):  # noqa: F811
    assert ctx.client.get(ADDRESSES, headers=ctx.as_driver).status_code == 403
    assert ctx.client.get(ADDRESSES).status_code == 401


def test_at_most_ten_addresses(ctx: Ctx):  # noqa: F811
    for i in range(10):
        assert add_address(ctx, label=f"A{i}").status_code == 201
    assert add_address(ctx, label="One more").status_code == 409


def test_address_can_be_edited(ctx: Ctx):  # noqa: F811
    made = add_address(ctx).json()
    r = ctx.client.patch(
        f"{ADDRESSES}/{made['id']}", headers=ctx.as_customer, json={"landmark": "Gate 2"}
    )
    assert r.json()["landmark"] == "Gate 2"
    assert (
        ctx.client.patch(f"{ADDRESSES}/{made['id']}", headers=ctx.as_customer, json={}).status_code
        == 422
    )


# ---- Default vehicle -------------------------------------------------------------------


def test_first_vehicle_is_default_and_the_default_can_move(ctx: Ctx):  # noqa: F811
    a = add_vehicle(ctx)
    b = add_vehicle(ctx, registration_number="KA01AB4321")
    assert a["is_default"] is True and b["is_default"] is False
    r = ctx.client.patch(
        f"{VEHICLES}/{b['id']}", headers=ctx.as_customer, json={"is_default": True}
    )
    assert r.status_code == 200 and r.json()["is_default"] is True
    defaults = [
        v["id"] for v in ctx.client.get(VEHICLES, headers=ctx.as_customer).json() if v["is_default"]
    ]
    assert defaults == [b["id"]]


def test_a_default_vehicle_cannot_be_unset_and_deleting_it_promotes_another(ctx: Ctx):  # noqa: F811
    a = add_vehicle(ctx)
    b = add_vehicle(ctx, registration_number="KA01AB4321")
    r = ctx.client.patch(
        f"{VEHICLES}/{a['id']}", headers=ctx.as_customer, json={"is_default": False}
    )
    assert r.json()["is_default"] is True
    assert ctx.client.delete(f"{VEHICLES}/{a['id']}", headers=ctx.as_customer).status_code == 204
    left = ctx.client.get(VEHICLES, headers=ctx.as_customer).json()
    assert [(v["id"], v["is_default"]) for v in left] == [(b["id"], True)]


@pytest.mark.parametrize("year", [1979, 2101])
def test_manufacturing_year_is_range_checked(ctx: Ctx, year):  # noqa: F811
    r = ctx.client.post(
        VEHICLES, headers=ctx.as_customer, json={**VEHICLE, "manufacturing_year": year}
    )
    assert r.status_code == 422


def test_manufacturing_year_is_saved_and_clearable(ctx: Ctx):  # noqa: F811
    v = add_vehicle(ctx, manufacturing_year=2021)
    assert v["manufacturing_year"] == 2021
    r = ctx.client.patch(
        f"{VEHICLES}/{v['id']}", headers=ctx.as_customer, json={"manufacturing_year": None}
    )
    assert r.json()["manufacturing_year"] is None


# ---- Maintenance reminders -------------------------------------------------------------


def reminder_body(vehicle_id: str, **over) -> dict:
    return {
        "vehicle_id": vehicle_id,
        "task": "oil_change",
        "title": "Engine oil change",
        "due_date": "2026-12-20",
        **over,
    }


def test_reminder_lifecycle(ctx: Ctx):  # noqa: F811
    v = add_vehicle(ctx)
    r = ctx.client.post(REMINDERS, headers=ctx.as_customer, json=reminder_body(v["id"]))
    assert r.status_code == 201, r.text
    made = r.json()
    assert (
        made["notify"] is True and made["completed_at"] is None and made["due_date"] == "2026-12-20"
    )
    url = f"{REMINDERS}/{made['id']}"
    done = ctx.client.post(f"{url}/complete", headers=ctx.as_customer).json()
    assert done["completed_at"] is not None
    reopened = ctx.client.post(f"{url}/reopen", headers=ctx.as_customer).json()
    assert reopened["completed_at"] is None
    edited = ctx.client.patch(
        url, headers=ctx.as_customer, json={"notify": False, "due_date": "2027-01-05"}
    )
    assert edited.json()["notify"] is False and edited.json()["due_date"] == "2027-01-05"
    assert ctx.client.delete(url, headers=ctx.as_customer).status_code == 204
    assert ctx.client.get(REMINDERS, headers=ctx.as_customer).json() == []


def test_a_reminder_needs_a_date_the_customer_chose(ctx: Ctx):  # noqa: F811
    v = add_vehicle(ctx)
    body = reminder_body(v["id"])
    del body["due_date"]
    assert ctx.client.post(REMINDERS, headers=ctx.as_customer, json=body).status_code == 422
    bad_task = reminder_body(v["id"], task="detailing")
    assert ctx.client.post(REMINDERS, headers=ctx.as_customer, json=bad_task).status_code == 422


def test_reminders_only_for_my_own_vehicles_and_private(ctx: Ctx):  # noqa: F811
    mine = add_vehicle(ctx)
    other, theirs = other_customer(ctx)
    their_vehicle = add_vehicle(ctx, headers=theirs)
    attempt = ctx.client.post(
        REMINDERS, headers=ctx.as_customer, json=reminder_body(their_vehicle["id"])
    )
    assert attempt.status_code == 404
    made = ctx.client.post(
        REMINDERS, headers=ctx.as_customer, json=reminder_body(mine["id"])
    ).json()
    url = f"{REMINDERS}/{made['id']}"
    assert ctx.client.get(REMINDERS, headers=theirs).json() == []
    assert ctx.client.post(f"{url}/complete", headers=theirs).status_code == 404
    assert ctx.client.patch(url, headers=theirs, json={"notify": False}).status_code == 404
    assert ctx.client.delete(url, headers=theirs).status_code == 404
    assert ctx.client.get(REMINDERS, headers=ctx.as_driver).status_code == 403


# ---- Coupons a customer can use --------------------------------------------------------


def test_available_coupons_hide_expired_inactive_and_used_ones():
    pw = PayWorld()
    make_coupon(pw, code="LIVE10", description="Ten off", min_order_amount="300")
    make_coupon(pw, code="OFF10", is_active=False)
    make_coupon(
        pw,
        code="OLD10",
        starts_at=(NOW - timedelta(days=9)).isoformat(),
        ends_at=(NOW - timedelta(days=2)).isoformat(),
    )
    url = f"{API}/coupons"
    shown = pw.client.get(url, headers=pw.cust).json()
    assert [c["code"] for c in shown] == ["LIVE10"]
    assert shown[0]["min_order_amount"] == "300.00"
    assert pw.client.get(url, headers=pw.ctx.as_driver).status_code == 403

    booked = pw.book(coupon_code="LIVE10")
    assert booked.status_code == 201, booked.text
    assert pw.client.get(url, headers=pw.cust).json() == []


# ---- Histories -------------------------------------------------------------------------


def test_payment_history_lists_my_paid_payments_only():
    pw = PayWorld()
    booking = pw.booking()
    pay(pw, booking["id"], "pay_adv1")
    rows = pw.client.get(f"{API}/payments", headers=pw.cust).json()
    assert len(rows) == 1
    row = rows[0]
    assert row["booking_code"].startswith("FF-") and row["kind"] == "advance"
    assert row["status"] == "successful" and row["transaction_id"] == "pay_adv1"
    _, theirs = other_customer(pw.ctx)
    assert pw.client.get(f"{API}/payments", headers=theirs).json() == []
    assert pw.client.get(f"{API}/payments", headers=pw.ctx.as_driver).status_code == 403


def test_a_payment_still_waiting_on_the_gateway_is_not_listed():
    pw = PayWorld()
    booking = pw.booking()
    pw.started(booking)  # the checkout was opened but never completed
    assert pw.client.get(f"{API}/payments", headers=pw.cust).json() == []


def test_vehicle_history_follows_the_vehicle_and_the_customer():
    pw = PayWorld()
    scooter = add_vehicle(pw.ctx)
    bike = add_vehicle(
        pw.ctx, registration_number="KA01AB4321", vehicle_type="bike", model="Splendor"
    )
    booking = pw.booking(vehicle_id=scooter["id"])
    pay(pw, booking["id"], "pay_h1")
    history = pw.client.get(f"{VEHICLES}/{scooter['id']}/history", headers=pw.cust).json()
    assert [i["booking_id"] for i in history["items"]] == [booking["id"]]
    assert history["items"][0]["amount_paid"] == "99.80"
    assert history["last_service_date"] is None  # nothing is completed yet
    empty = pw.client.get(f"{VEHICLES}/{bike['id']}/history", headers=pw.cust).json()
    assert empty["items"] == []

    other, theirs = other_customer(pw.ctx)
    assert pw.client.get(f"{VEHICLES}/{scooter['id']}/history", headers=theirs).status_code == 404
    assert pw.client.get(f"{VEHICLES}/{uuid.uuid4()}/history", headers=pw.cust).status_code == 404


def test_vehicle_history_shows_approved_parts_of_a_completed_service():
    from tests.test_billing_api import driver_step, in_progress, raise_extra

    pw = PayWorld()
    scooter = add_vehicle(pw.ctx)
    booking = pw.booking(vehicle_id=scooter["id"])
    pay(pw, booking["id"], "pay_adv2")
    assert (
        pw.client.put(
            f"{API}/admin/bookings/{booking['id']}/driver",
            headers=pw.ctx.as_admin,
            json={"driver_id": str(pw.ctx.driver.id)},
        ).status_code
        == 200
    )
    for step in ("on_the_way", "in_progress"):
        assert driver_step(pw, booking["id"], step).status_code == 200
    extra = raise_extra(pw, booking["id"], amount="200.00", name="Brake pads").json()
    ok = pw.client.post(
        f"{API}/bookings/{booking['id']}/extras/{extra['id']}/approve", headers=pw.cust
    )
    assert ok.status_code == 200, ok.text
    assert driver_step(pw, booking["id"], "completed").status_code == 200
    history = pw.client.get(f"{VEHICLES}/{scooter['id']}/history", headers=pw.cust).json()
    item = history["items"][0]
    assert item["status"] == "completed"
    assert [(p["name"], p["amount"]) for p in item["parts_replaced"]] == [("Brake pads", "200.00")]
    assert history["last_service_date"] is not None
    assert in_progress  # imported helper kept for readers of this module
