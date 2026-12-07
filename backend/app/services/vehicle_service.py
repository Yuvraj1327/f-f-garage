"""A customer's saved vehicles. Every call is scoped to that customer: someone
else's vehicle is reported as not found, never as forbidden."""

from uuid import UUID

from app.core.errors import ConflictError, NotFoundError
from app.db.vehicle_repository import VehicleRepository
from app.schemas.profile import ProfileOut
from app.schemas.vehicle import VehicleCreate, VehicleOut, VehicleUpdate

MAX_VEHICLES = 10
_NOT_FOUND = "Vehicle not found"


class VehicleService:
    def __init__(self, vehicles: VehicleRepository) -> None:
        self._vehicles = vehicles

    def list(self, customer: ProfileOut) -> list[VehicleOut]:
        return self._vehicles.list_for(customer.id)

    def get(self, customer: ProfileOut, vehicle_id: UUID) -> VehicleOut:
        found = self._vehicles.get(customer.id, vehicle_id)
        if found is None:
            raise NotFoundError(_NOT_FOUND)
        return found

    def _clear_default(self, customer_id: UUID, *, except_id: UUID | None = None) -> None:
        """At most one default per customer (the database enforces it too)."""
        for vehicle in self._vehicles.list_for(customer_id):
            if vehicle.is_default and vehicle.id != except_id:
                self._vehicles.update(customer_id, vehicle.id, {"is_default": False})

    def create(self, customer: ProfileOut, payload: VehicleCreate) -> VehicleOut:
        existing = self._vehicles.list_for(customer.id)
        if len(existing) >= MAX_VEHICLES:
            raise ConflictError(f"You can save up to {MAX_VEHICLES} vehicles")
        values = payload.model_dump(mode="json")
        # The first vehicle is the default; so is one the customer asks to make default.
        values["is_default"] = payload.is_default or not existing
        if values["is_default"]:
            self._clear_default(customer.id)
        return self._vehicles.create(customer.id, values)

    def update(self, customer: ProfileOut, vehicle_id: UUID, payload: VehicleUpdate) -> VehicleOut:
        values = payload.to_update_values()
        current = self.get(customer, vehicle_id)
        if values.get("is_default") is False:
            # A default vehicle stays default until another one replaces it.
            values.pop("is_default")
        elif values.get("is_default"):
            self._clear_default(customer.id, except_id=vehicle_id)
        if not values:
            return current
        updated = self._vehicles.update(customer.id, vehicle_id, values)
        if updated is None:
            raise NotFoundError(_NOT_FOUND)
        return updated

    def delete(self, customer: ProfileOut, vehicle_id: UUID) -> None:
        current = self.get(customer, vehicle_id)
        if not self._vehicles.delete(customer.id, vehicle_id):
            raise NotFoundError(_NOT_FOUND)
        if current.is_default:
            remaining = self._vehicles.list_for(customer.id)
            if remaining:
                self._vehicles.update(customer.id, remaining[0].id, {"is_default": True})
