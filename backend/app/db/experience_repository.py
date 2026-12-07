"""Banners, saved addresses, FAQs and maintenance reminders in Supabase (service role).

One small repository for four simple tables. Rows that belong to a customer are always
read and written together with the customer id, so someone else's row is never touched.
"""

from typing import Any, Protocol
from uuid import UUID

from supabase import Client

from app.db.postgrest import run


class ExperienceRepository(Protocol):
    # Banners
    def list_banners(self, *, active_only: bool) -> list[dict[str, Any]]: ...
    def create_banner(self, values: dict[str, Any]) -> dict[str, Any]: ...
    def update_banner(self, banner_id: UUID, values: dict[str, Any]) -> dict[str, Any] | None: ...
    def delete_banner(self, banner_id: UUID) -> bool: ...

    # FAQs
    def list_faqs(self, *, active_only: bool) -> list[dict[str, Any]]: ...
    def create_faq(self, values: dict[str, Any]) -> dict[str, Any]: ...
    def update_faq(self, faq_id: UUID, values: dict[str, Any]) -> dict[str, Any] | None: ...
    def delete_faq(self, faq_id: UUID) -> bool: ...

    # Addresses (customer-owned)
    def list_addresses(self, customer_id: UUID) -> list[dict[str, Any]]: ...
    def get_address(self, customer_id: UUID, address_id: UUID) -> dict[str, Any] | None: ...
    def create_address(self, customer_id: UUID, values: dict[str, Any]) -> dict[str, Any]: ...
    def update_address(
        self, customer_id: UUID, address_id: UUID, values: dict[str, Any]
    ) -> dict[str, Any] | None: ...
    def delete_address(self, customer_id: UUID, address_id: UUID) -> bool: ...

    # Reminders (customer-owned)
    def list_reminders(self, customer_id: UUID) -> list[dict[str, Any]]: ...
    def get_reminder(self, customer_id: UUID, reminder_id: UUID) -> dict[str, Any] | None: ...
    def create_reminder(self, customer_id: UUID, values: dict[str, Any]) -> dict[str, Any]: ...
    def update_reminder(
        self, customer_id: UUID, reminder_id: UUID, values: dict[str, Any]
    ) -> dict[str, Any] | None: ...
    def delete_reminder(self, customer_id: UUID, reminder_id: UUID) -> bool: ...


class SupabaseExperienceRepository:
    def __init__(self, client: Client) -> None:
        self._client = client

    # ---- generic helpers -------------------------------------------------------------
    def _list(self, table: str, order: list[str], **eq: Any) -> list[dict[str, Any]]:
        query = self._client.table(table).select("*")
        for column, value in eq.items():
            query = query.eq(column, value)
        for column in order:
            query = query.order(column)
        return run(query)

    def _get(self, table: str, row_id: UUID, **eq: Any) -> dict[str, Any] | None:
        query = self._client.table(table).select("*").eq("id", str(row_id))
        for column, value in eq.items():
            query = query.eq(column, value)
        rows = run(query.limit(1))
        return rows[0] if rows else None

    def _insert(self, table: str, values: dict[str, Any], hints: dict[str, str] | None = None):
        return run(self._client.table(table).insert(values), conflict_hints=hints)[0]

    def _update(
        self, table: str, row_id: UUID, values: dict[str, Any], **eq: Any
    ) -> dict[str, Any] | None:
        query = self._client.table(table).update(values).eq("id", str(row_id))
        for column, value in eq.items():
            query = query.eq(column, value)
        rows = run(query)
        return rows[0] if rows else None

    def _delete(self, table: str, row_id: UUID, **eq: Any) -> bool:
        query = self._client.table(table).delete().eq("id", str(row_id))
        for column, value in eq.items():
            query = query.eq(column, value)
        return bool(run(query))

    # ---- banners ---------------------------------------------------------------------
    def list_banners(self, *, active_only: bool) -> list[dict[str, Any]]:
        filters = {"is_active": True} if active_only else {}
        return self._list("home_banners", ["display_order", "created_at"], **filters)

    def create_banner(self, values: dict[str, Any]) -> dict[str, Any]:
        return self._insert("home_banners", values)

    def update_banner(self, banner_id: UUID, values: dict[str, Any]) -> dict[str, Any] | None:
        return self._update("home_banners", banner_id, values)

    def delete_banner(self, banner_id: UUID) -> bool:
        return self._delete("home_banners", banner_id)

    # ---- faqs ------------------------------------------------------------------------
    def list_faqs(self, *, active_only: bool) -> list[dict[str, Any]]:
        filters = {"is_active": True} if active_only else {}
        return self._list("faqs", ["display_order", "created_at"], **filters)

    def create_faq(self, values: dict[str, Any]) -> dict[str, Any]:
        return self._insert("faqs", values)

    def update_faq(self, faq_id: UUID, values: dict[str, Any]) -> dict[str, Any] | None:
        return self._update("faqs", faq_id, values)

    def delete_faq(self, faq_id: UUID) -> bool:
        return self._delete("faqs", faq_id)

    # ---- addresses -------------------------------------------------------------------
    def list_addresses(self, customer_id: UUID) -> list[dict[str, Any]]:
        return self._list("customer_addresses", ["created_at"], customer_id=str(customer_id))

    def get_address(self, customer_id: UUID, address_id: UUID) -> dict[str, Any] | None:
        return self._get("customer_addresses", address_id, customer_id=str(customer_id))

    def create_address(self, customer_id: UUID, values: dict[str, Any]) -> dict[str, Any]:
        return self._insert("customer_addresses", {**values, "customer_id": str(customer_id)})

    def update_address(
        self, customer_id: UUID, address_id: UUID, values: dict[str, Any]
    ) -> dict[str, Any] | None:
        return self._update("customer_addresses", address_id, values, customer_id=str(customer_id))

    def delete_address(self, customer_id: UUID, address_id: UUID) -> bool:
        return self._delete("customer_addresses", address_id, customer_id=str(customer_id))

    # ---- reminders -------------------------------------------------------------------
    def list_reminders(self, customer_id: UUID) -> list[dict[str, Any]]:
        return self._list(
            "maintenance_reminders", ["due_date", "created_at"], customer_id=str(customer_id)
        )

    def get_reminder(self, customer_id: UUID, reminder_id: UUID) -> dict[str, Any] | None:
        return self._get("maintenance_reminders", reminder_id, customer_id=str(customer_id))

    def create_reminder(self, customer_id: UUID, values: dict[str, Any]) -> dict[str, Any]:
        return self._insert("maintenance_reminders", {**values, "customer_id": str(customer_id)})

    def update_reminder(
        self, customer_id: UUID, reminder_id: UUID, values: dict[str, Any]
    ) -> dict[str, Any] | None:
        return self._update(
            "maintenance_reminders", reminder_id, values, customer_id=str(customer_id)
        )

    def delete_reminder(self, customer_id: UUID, reminder_id: UUID) -> bool:
        return self._delete("maintenance_reminders", reminder_id, customer_id=str(customer_id))
