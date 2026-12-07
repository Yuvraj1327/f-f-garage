"""In-memory banners, FAQs, addresses and reminders for the tests. It keeps the database's
own rules (one default address per customer, rows belong to one customer)."""

import uuid
from datetime import UTC, datetime
from typing import Any
from uuid import UUID

from app.core.errors import ConflictError


class FakeExperience:
    def __init__(self) -> None:
        self.banners: dict[UUID, dict[str, Any]] = {}
        self.faqs: dict[UUID, dict[str, Any]] = {}
        self.addresses: dict[UUID, dict[str, Any]] = {}
        self.reminders: dict[UUID, dict[str, Any]] = {}

    # ---- helpers --------------------------------------------------------------------
    @staticmethod
    def _new(values: dict[str, Any], **extra: Any) -> dict[str, Any]:
        return {"id": str(uuid.uuid4()), **values, **extra}

    @staticmethod
    def _sorted(rows, *keys: str):
        return sorted(rows, key=lambda r: tuple(str(r.get(k, "")) for k in keys))

    # ---- banners --------------------------------------------------------------------
    def list_banners(self, *, active_only: bool) -> list[dict[str, Any]]:
        rows = [b for b in self.banners.values() if b["is_active"] or not active_only]
        return sorted(rows, key=lambda r: r["display_order"])

    def create_banner(self, values: dict[str, Any]) -> dict[str, Any]:
        row = self._new(values)
        self.banners[UUID(row["id"])] = row
        return row

    def update_banner(self, banner_id: UUID, values: dict[str, Any]) -> dict[str, Any] | None:
        if banner_id not in self.banners:
            return None
        self.banners[banner_id].update(values)
        return self.banners[banner_id]

    def delete_banner(self, banner_id: UUID) -> bool:
        return self.banners.pop(banner_id, None) is not None

    # ---- faqs -----------------------------------------------------------------------
    def list_faqs(self, *, active_only: bool) -> list[dict[str, Any]]:
        rows = [f for f in self.faqs.values() if f["is_active"] or not active_only]
        return sorted(rows, key=lambda r: r["display_order"])

    def create_faq(self, values: dict[str, Any]) -> dict[str, Any]:
        row = self._new(values)
        self.faqs[UUID(row["id"])] = row
        return row

    def update_faq(self, faq_id: UUID, values: dict[str, Any]) -> dict[str, Any] | None:
        if faq_id not in self.faqs:
            return None
        self.faqs[faq_id].update(values)
        return self.faqs[faq_id]

    def delete_faq(self, faq_id: UUID) -> bool:
        return self.faqs.pop(faq_id, None) is not None

    # ---- addresses ------------------------------------------------------------------
    def list_addresses(self, customer_id: UUID) -> list[dict[str, Any]]:
        return [a for a in self.addresses.values() if a["customer_id"] == str(customer_id)]

    def get_address(self, customer_id: UUID, address_id: UUID) -> dict[str, Any] | None:
        row = self.addresses.get(address_id)
        return row if row and row["customer_id"] == str(customer_id) else None

    def create_address(self, customer_id: UUID, values: dict[str, Any]) -> dict[str, Any]:
        if values.get("is_default") and any(
            a["is_default"] for a in self.list_addresses(customer_id)
        ):
            raise ConflictError("One default address only")
        row = self._new(values, customer_id=str(customer_id))
        self.addresses[UUID(row["id"])] = row
        return row

    def update_address(
        self, customer_id: UUID, address_id: UUID, values: dict[str, Any]
    ) -> dict[str, Any] | None:
        row = self.get_address(customer_id, address_id)
        if row is None:
            return None
        if values.get("is_default") and any(
            a["is_default"] and a["id"] != row["id"] for a in self.list_addresses(customer_id)
        ):
            raise ConflictError("One default address only")
        row.update(values)
        return row

    def delete_address(self, customer_id: UUID, address_id: UUID) -> bool:
        if self.get_address(customer_id, address_id) is None:
            return False
        del self.addresses[address_id]
        return True

    # ---- reminders ------------------------------------------------------------------
    def list_reminders(self, customer_id: UUID) -> list[dict[str, Any]]:
        rows = [r for r in self.reminders.values() if r["customer_id"] == str(customer_id)]
        return self._sorted(rows, "due_date")

    def get_reminder(self, customer_id: UUID, reminder_id: UUID) -> dict[str, Any] | None:
        row = self.reminders.get(reminder_id)
        return row if row and row["customer_id"] == str(customer_id) else None

    def create_reminder(self, customer_id: UUID, values: dict[str, Any]) -> dict[str, Any]:
        row = self._new(
            values,
            customer_id=str(customer_id),
            completed_at=None,
            created_at=datetime.now(UTC).isoformat(),
        )
        self.reminders[UUID(row["id"])] = row
        return row

    def update_reminder(
        self, customer_id: UUID, reminder_id: UUID, values: dict[str, Any]
    ) -> dict[str, Any] | None:
        row = self.get_reminder(customer_id, reminder_id)
        if row is None:
            return None
        row.update(values)
        return row

    def delete_reminder(self, customer_id: UUID, reminder_id: UUID) -> bool:
        if self.get_reminder(customer_id, reminder_id) is None:
            return False
        del self.reminders[reminder_id]
        return True
