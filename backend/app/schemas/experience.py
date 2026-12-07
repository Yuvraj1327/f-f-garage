"""API contracts for the customer app's home banners, saved addresses, FAQs, maintenance
reminders, available coupons, vehicle service history and payment history."""

import re
from datetime import date, datetime
from decimal import Decimal
from typing import Annotated, Literal
from uuid import UUID

from pydantic import AfterValidator, BaseModel, ConfigDict, Field, model_validator

from app.domain.enums import BookingStatus, PaymentStatus
from app.schemas.billing import Amount
from app.schemas.common import PatchModel, optional_text, single_line

# ---- Home banners ---------------------------------------------------------------------

BannerDestination = Literal["services", "bookings", "garage", "offers", "support", "service"]


def _https_url(raw: str | None) -> str | None:
    if raw is None:
        return None
    value = raw.strip()
    if not value:
        return None
    if not re.fullmatch(r"https://[^\s]{4,480}", value):
        raise ValueError("The image must be an https:// link")
    return value


ImageLink = Annotated[str | None, AfterValidator(_https_url)]


class BannerCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    title: Annotated[str, single_line(1, 80)]
    subtitle: Annotated[str | None, optional_text(160)] = None
    image_url: ImageLink = None
    cta_label: Annotated[str | None, optional_text(30)] = None
    destination: BannerDestination = "services"
    service_id: UUID | None = None
    display_order: int = Field(default=0, ge=0, le=10_000)
    is_active: bool = True
    starts_at: datetime | None = None
    ends_at: datetime | None = None

    @model_validator(mode="after")
    def _consistent(self) -> "BannerCreate":
        if self.destination == "service" and self.service_id is None:
            raise ValueError("Choose the service this banner opens")
        if self.destination != "service":
            self.service_id = None
        if self.starts_at and self.ends_at and self.ends_at <= self.starts_at:
            raise ValueError("The end must be after the start")
        return self


class BannerUpdate(PatchModel):
    nullable = frozenset(
        {"subtitle", "image_url", "cta_label", "service_id", "starts_at", "ends_at"}
    )

    title: Annotated[str, single_line(1, 80)] | None = None
    subtitle: Annotated[str | None, optional_text(160)] = None
    image_url: ImageLink = None
    cta_label: Annotated[str | None, optional_text(30)] = None
    destination: BannerDestination | None = None
    service_id: UUID | None = None
    display_order: int | None = Field(default=None, ge=0, le=10_000)
    is_active: bool | None = None
    starts_at: datetime | None = None
    ends_at: datetime | None = None


class BannerOut(BaseModel):
    model_config = ConfigDict(extra="ignore")

    id: UUID
    title: str
    subtitle: str | None = None
    image_url: str | None = None
    cta_label: str | None = None
    destination: BannerDestination
    service_id: UUID | None = None
    display_order: int
    is_active: bool
    starts_at: datetime | None = None
    ends_at: datetime | None = None


# ---- Saved addresses ------------------------------------------------------------------

Label = Annotated[str, single_line(1, 30)]
Line = Annotated[str, single_line(3, 200)]
City = Annotated[str, single_line(2, 60)]
Pincode = Annotated[str, Field(pattern=r"^[1-9][0-9]{5}$")]


class AddressCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    label: Label
    address_line: Line
    landmark: Annotated[str | None, optional_text(100)] = None
    city: City
    state: Annotated[str | None, optional_text(60)] = None
    pincode: Pincode
    latitude: Annotated[Decimal, Field(ge=-90, le=90, decimal_places=6)] | None = None
    longitude: Annotated[Decimal, Field(ge=-180, le=180, decimal_places=6)] | None = None
    is_default: bool = False

    @model_validator(mode="after")
    def _pair(self) -> "AddressCreate":
        if (self.latitude is None) != (self.longitude is None):
            raise ValueError("Send both latitude and longitude, or neither")
        return self


class AddressUpdate(PatchModel):
    nullable = frozenset({"landmark", "state", "latitude", "longitude"})

    label: Label | None = None
    address_line: Line | None = None
    landmark: Annotated[str | None, optional_text(100)] = None
    city: City | None = None
    state: Annotated[str | None, optional_text(60)] = None
    pincode: Pincode | None = None
    latitude: Annotated[Decimal, Field(ge=-90, le=90, decimal_places=6)] | None = None
    longitude: Annotated[Decimal, Field(ge=-180, le=180, decimal_places=6)] | None = None
    is_default: bool | None = None


class AddressOut(BaseModel):
    model_config = ConfigDict(extra="ignore")

    id: UUID
    label: str
    address_line: str
    landmark: str | None = None
    city: str
    state: str | None = None
    pincode: str
    latitude: float | None = None
    longitude: float | None = None
    is_default: bool = False


# ---- FAQs -----------------------------------------------------------------------------


class FaqCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    question: Annotated[str, single_line(3, 200)]
    answer: Annotated[str, optional_text(1500)]
    display_order: int = Field(default=0, ge=0, le=10_000)
    is_active: bool = True

    @model_validator(mode="after")
    def _answer_present(self) -> "FaqCreate":
        if not self.answer:
            raise ValueError("An answer is required")
        return self


class FaqUpdate(PatchModel):
    question: Annotated[str, single_line(3, 200)] | None = None
    answer: Annotated[str | None, optional_text(1500)] = None
    display_order: int | None = Field(default=None, ge=0, le=10_000)
    is_active: bool | None = None


class FaqOut(BaseModel):
    model_config = ConfigDict(extra="ignore")

    id: UUID
    question: str
    answer: str
    display_order: int
    is_active: bool


# ---- Maintenance reminders ------------------------------------------------------------

ReminderTask = Literal[
    "general_service", "oil_change", "brake_check", "battery_check", "chain_maintenance", "other"
]


class ReminderCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    vehicle_id: UUID
    task: ReminderTask
    title: Annotated[str, single_line(1, 80)]
    notes: Annotated[str | None, optional_text(300)] = None
    # Always chosen by the customer: the server never makes a date up.
    due_date: date
    notify: bool = True


class ReminderUpdate(PatchModel):
    nullable = frozenset({"notes"})

    task: ReminderTask | None = None
    title: Annotated[str, single_line(1, 80)] | None = None
    notes: Annotated[str | None, optional_text(300)] = None
    due_date: date | None = None
    notify: bool | None = None


class ReminderOut(BaseModel):
    model_config = ConfigDict(extra="ignore")

    id: UUID
    vehicle_id: UUID
    task: ReminderTask
    title: str
    notes: str | None = None
    due_date: date
    notify: bool
    completed_at: datetime | None = None
    created_at: datetime


# ---- Coupons a customer can use -------------------------------------------------------


class AvailableCouponOut(BaseModel):
    code: str
    description: str | None = None
    discount_type: Literal["percent", "flat"]
    discount_value: Amount
    max_discount: Amount | None = None
    min_order_amount: Amount
    ends_at: datetime | None = None
    starts_at: datetime | None = None


# ---- Vehicle service history ----------------------------------------------------------


class HistoryPart(BaseModel):
    name: str
    amount: Amount


class VehicleHistoryItem(BaseModel):
    booking_id: UUID
    booking_code: str
    service_name: str
    package_name: str
    status: BookingStatus
    scheduled_date: date
    completed_at: datetime | None = None
    total_amount: Amount
    amount_paid: Amount
    # Spare parts and oil the customer approved on this booking.
    parts_replaced: list[HistoryPart] = Field(default_factory=list)


class VehicleHistoryOut(BaseModel):
    vehicle_id: UUID
    items: list[VehicleHistoryItem]
    last_service_date: date | None = None


# ---- Payment history ------------------------------------------------------------------


class PaymentHistoryItem(BaseModel):
    id: UUID
    booking_id: UUID
    booking_code: str
    service_name: str
    kind: str
    status: PaymentStatus
    amount: Amount
    currency: str
    method: str | None = None
    receipt: str | None = None
    transaction_id: str | None = None
    paid_at: datetime | None = None
    created_at: datetime
