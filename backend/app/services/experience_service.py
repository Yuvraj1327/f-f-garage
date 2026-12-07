"""Customer-app extras: banners, FAQs, saved addresses, maintenance reminders, and the
vehicle-service and payment histories.

Customer-owned things are always looked up with the customer's id, so someone else's
address, reminder or vehicle is reported as not found, never as forbidden. Histories are
read from the bookings and payments that already exist; nothing is stored twice.
"""

import logging
from collections.abc import Callable
from datetime import UTC, datetime
from decimal import Decimal
from typing import Any
from uuid import UUID

from app.core.errors import ConflictError, NotFoundError
from app.db.booking_repository import BookingRepository
from app.db.experience_repository import ExperienceRepository
from app.db.extra_request_repository import ExtraRequestRepository
from app.db.payment_repository import PaymentRepository
from app.db.vehicle_repository import VehicleRepository
from app.domain import booking as booking_rules
from app.domain.enums import BookingStatus, PaymentStatus
from app.schemas.experience import (
    AddressCreate,
    AddressOut,
    AddressUpdate,
    BannerCreate,
    BannerOut,
    BannerUpdate,
    FaqCreate,
    FaqOut,
    FaqUpdate,
    HistoryPart,
    PaymentHistoryItem,
    ReminderCreate,
    ReminderOut,
    ReminderUpdate,
    VehicleHistoryItem,
    VehicleHistoryOut,
)
from app.schemas.profile import ProfileOut

logger = logging.getLogger(__name__)

MAX_ADDRESSES = 10
MAX_REMINDERS = 50
# How many of a customer's newest bookings the histories look through.
HISTORY_WINDOW = 200


def _live(banner: dict[str, Any], now: datetime) -> bool:
    """A banner shows only inside its optional start/end window."""
    starts, ends = banner.get("starts_at"), banner.get("ends_at")
    if starts and now < datetime.fromisoformat(str(starts).replace("Z", "+00:00")):
        return False
    if ends and now > datetime.fromisoformat(str(ends).replace("Z", "+00:00")):
        return False
    return True


class ExperienceService:
    def __init__(
        self,
        repo: ExperienceRepository,
        vehicles: VehicleRepository,
        bookings: BookingRepository,
        payments: PaymentRepository,
        extras: ExtraRequestRepository,
        clock: Callable[[], datetime] | None = None,
    ) -> None:
        self._repo = repo
        self._vehicles = vehicles
        self._bookings = bookings
        self._payments = payments
        self._extras = extras
        self._clock = clock or (lambda: datetime.now(UTC))

    # ---- Banners -----------------------------------------------------------------------
    def banners(self) -> list[BannerOut]:
        now = self._clock()
        return [
            BannerOut.model_validate(b)
            for b in self._repo.list_banners(active_only=True)
            if _live(b, now)
        ]

    def banners_admin(self) -> list[BannerOut]:
        return [BannerOut.model_validate(b) for b in self._repo.list_banners(active_only=False)]

    def create_banner(self, admin: ProfileOut, payload: BannerCreate) -> BannerOut:
        row = self._repo.create_banner(payload.model_dump(mode="json"))
        logger.info("admin %s created banner %s", admin.id, row["id"])
        return BannerOut.model_validate(row)

    def update_banner(self, admin: ProfileOut, banner_id: UUID, payload: BannerUpdate) -> BannerOut:
        row = self._repo.update_banner(banner_id, payload.to_update_values())
        if row is None:
            raise NotFoundError("Banner not found")
        return BannerOut.model_validate(row)

    def delete_banner(self, admin: ProfileOut, banner_id: UUID) -> None:
        if not self._repo.delete_banner(banner_id):
            raise NotFoundError("Banner not found")

    # ---- FAQs --------------------------------------------------------------------------
    def faqs(self) -> list[FaqOut]:
        return [FaqOut.model_validate(f) for f in self._repo.list_faqs(active_only=True)]

    def faqs_admin(self) -> list[FaqOut]:
        return [FaqOut.model_validate(f) for f in self._repo.list_faqs(active_only=False)]

    def create_faq(self, admin: ProfileOut, payload: FaqCreate) -> FaqOut:
        return FaqOut.model_validate(self._repo.create_faq(payload.model_dump(mode="json")))

    def update_faq(self, admin: ProfileOut, faq_id: UUID, payload: FaqUpdate) -> FaqOut:
        row = self._repo.update_faq(faq_id, payload.to_update_values())
        if row is None:
            raise NotFoundError("FAQ not found")
        return FaqOut.model_validate(row)

    def delete_faq(self, admin: ProfileOut, faq_id: UUID) -> None:
        if not self._repo.delete_faq(faq_id):
            raise NotFoundError("FAQ not found")

    # ---- Saved addresses ---------------------------------------------------------------
    def addresses(self, customer: ProfileOut) -> list[AddressOut]:
        return [AddressOut.model_validate(a) for a in self._repo.list_addresses(customer.id)]

    def _clear_default_address(self, customer_id: UUID, except_id: UUID | None = None) -> None:
        for row in self._repo.list_addresses(customer_id):
            if row.get("is_default") and UUID(str(row["id"])) != except_id:
                self._repo.update_address(customer_id, UUID(str(row["id"])), {"is_default": False})

    def create_address(self, customer: ProfileOut, payload: AddressCreate) -> AddressOut:
        existing = self._repo.list_addresses(customer.id)
        if len(existing) >= MAX_ADDRESSES:
            raise ConflictError(f"You can save up to {MAX_ADDRESSES} addresses")
        values = payload.model_dump(mode="json")
        values["is_default"] = payload.is_default or not existing
        if values["is_default"]:
            self._clear_default_address(customer.id)
        return AddressOut.model_validate(self._repo.create_address(customer.id, values))

    def update_address(
        self, customer: ProfileOut, address_id: UUID, payload: AddressUpdate
    ) -> AddressOut:
        current = self._repo.get_address(customer.id, address_id)
        if current is None:
            raise NotFoundError("Address not found")
        values = payload.to_update_values()
        if values.get("is_default") is False:
            values.pop("is_default")
        elif values.get("is_default"):
            self._clear_default_address(customer.id, except_id=address_id)
        if not values:
            return AddressOut.model_validate(current)
        row = self._repo.update_address(customer.id, address_id, values)
        if row is None:
            raise NotFoundError("Address not found")
        return AddressOut.model_validate(row)

    def delete_address(self, customer: ProfileOut, address_id: UUID) -> None:
        current = self._repo.get_address(customer.id, address_id)
        if current is None or not self._repo.delete_address(customer.id, address_id):
            raise NotFoundError("Address not found")
        if current.get("is_default"):
            rest = self._repo.list_addresses(customer.id)
            if rest:
                self._repo.update_address(
                    customer.id, UUID(str(rest[0]["id"])), {"is_default": True}
                )

    # ---- Maintenance reminders ---------------------------------------------------------
    def reminders(self, customer: ProfileOut) -> list[ReminderOut]:
        return [ReminderOut.model_validate(r) for r in self._repo.list_reminders(customer.id)]

    def create_reminder(self, customer: ProfileOut, payload: ReminderCreate) -> ReminderOut:
        if self._vehicles.get(customer.id, payload.vehicle_id) is None:
            raise NotFoundError("Vehicle not found")
        if len(self._repo.list_reminders(customer.id)) >= MAX_REMINDERS:
            raise ConflictError(f"You can keep up to {MAX_REMINDERS} reminders")
        row = self._repo.create_reminder(customer.id, payload.model_dump(mode="json"))
        return ReminderOut.model_validate(row)

    def update_reminder(
        self, customer: ProfileOut, reminder_id: UUID, payload: ReminderUpdate
    ) -> ReminderOut:
        row = self._repo.update_reminder(customer.id, reminder_id, payload.to_update_values())
        if row is None:
            raise NotFoundError("Reminder not found")
        return ReminderOut.model_validate(row)

    def set_reminder_done(self, customer: ProfileOut, reminder_id: UUID, done: bool) -> ReminderOut:
        value = self._clock().isoformat() if done else None
        row = self._repo.update_reminder(customer.id, reminder_id, {"completed_at": value})
        if row is None:
            raise NotFoundError("Reminder not found")
        return ReminderOut.model_validate(row)

    def delete_reminder(self, customer: ProfileOut, reminder_id: UUID) -> None:
        if not self._repo.delete_reminder(customer.id, reminder_id):
            raise NotFoundError("Reminder not found")

    # ---- Histories ---------------------------------------------------------------------
    def vehicle_history(self, customer: ProfileOut, vehicle_id: UUID) -> VehicleHistoryOut:
        vehicle = self._vehicles.get(customer.id, vehicle_id)
        if vehicle is None:
            raise NotFoundError("Vehicle not found")
        records, _ = self._bookings.list_for_customer(
            customer.id, statuses=None, limit=HISTORY_WINDOW, offset=0
        )
        # A booking keeps its own copy of the plate, so history survives edits and deletes.
        mine = [
            r
            for r in records
            if r.vehicle_registration == vehicle.registration_number
            and r.status != BookingStatus.PENDING_PAYMENT
        ]
        paid = self._payments.for_bookings([r.id for r in mine])
        items: list[VehicleHistoryItem] = []
        for record in mine:
            parts: list[HistoryPart] = []
            if record.status == BookingStatus.COMPLETED:
                parts = [
                    HistoryPart(name=e.name, amount=e.amount)
                    for e in self._extras.list_for_booking(record.id)
                    if e.status == "approved"
                    and e.charge_type.value in ("spare_part", "engine_oil")
                ]
            amount_paid = sum(
                (p.amount for p in paid.get(record.id, []) if p.status == PaymentStatus.SUCCESSFUL),
                Decimal("0"),
            )
            items.append(
                VehicleHistoryItem(
                    booking_id=record.id,
                    booking_code=booking_rules.booking_code(record.booking_number),
                    service_name=record.service_name,
                    package_name=record.package_name,
                    status=record.status,
                    scheduled_date=record.scheduled_date,
                    completed_at=record.completed_at,
                    total_amount=record.total_amount,
                    amount_paid=amount_paid,
                    parts_replaced=parts,
                )
            )
        completed = [i.completed_at.date() for i in items if i.completed_at]
        return VehicleHistoryOut(
            vehicle_id=vehicle_id,
            items=items,
            last_service_date=max(completed) if completed else None,
        )

    def payment_history(self, customer: ProfileOut) -> list[PaymentHistoryItem]:
        records, _ = self._bookings.list_for_customer(
            customer.id, statuses=None, limit=HISTORY_WINDOW, offset=0
        )
        by_id = {r.id: r for r in records}
        grouped = self._payments.for_bookings(list(by_id))
        items: list[PaymentHistoryItem] = []
        for booking_id, rows in grouped.items():
            booking = by_id.get(booking_id)
            if booking is None:
                continue
            for p in rows:
                # An attempt still waiting on the gateway is not a payment yet.
                if p.status == PaymentStatus.PENDING:
                    continue
                items.append(
                    PaymentHistoryItem(
                        id=p.id,
                        booking_id=booking_id,
                        booking_code=booking_rules.booking_code(booking.booking_number),
                        service_name=booking.service_name,
                        kind=p.kind,
                        status=p.status,
                        amount=p.amount,
                        currency=p.currency,
                        method=p.method,
                        receipt=p.receipt,
                        transaction_id=p.provider_payment_id,
                        paid_at=p.paid_at,
                        created_at=p.created_at,
                    )
                )
        items.sort(key=lambda i: i.paid_at or i.created_at, reverse=True)
        return items
