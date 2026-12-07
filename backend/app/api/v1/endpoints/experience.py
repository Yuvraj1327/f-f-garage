"""The customer app's banners, FAQs, saved addresses, maintenance reminders, usable coupons,
vehicle service history and payment history, plus the admin endpoints that manage banners
and FAQs. Customers only ever reach their own rows (anything else is a 404)."""

from uuid import UUID

from fastapi import APIRouter, Response, status

from app.api.auth import AdminDep, CurrentUserDep, CustomerDep
from app.api.deps import CouponServiceDep, ExperienceServiceDep
from app.schemas.experience import (
    AddressCreate,
    AddressOut,
    AddressUpdate,
    AvailableCouponOut,
    BannerCreate,
    BannerOut,
    BannerUpdate,
    FaqCreate,
    FaqOut,
    FaqUpdate,
    PaymentHistoryItem,
    ReminderCreate,
    ReminderOut,
    ReminderUpdate,
    VehicleHistoryOut,
)

router = APIRouter(tags=["Customer app"])
admin_router = APIRouter(prefix="/admin", tags=["Admin: banners and FAQs"])

_AUTH = {
    401: {"description": "Missing, invalid or expired access token"},
    403: {"description": "Caller is not a customer"},
}
_ADMIN = {
    401: {"description": "Missing, invalid or expired access token"},
    403: {"description": "Admin access required"},
}
_MISSING = {404: {"description": "Not found among yours"}}


def _no_content() -> Response:
    return Response(status_code=status.HTTP_204_NO_CONTENT)


# ---- Read by any signed-in user ------------------------------------------------------


@router.get("/banners", response_model=list[BannerOut], summary="Home banners", responses=_AUTH)
def list_banners(_user: CurrentUserDep, service: ExperienceServiceDep) -> list[BannerOut]:
    """Active banners inside their start/end window, in the order the garage chose."""
    return service.banners()


@router.get("/support/faqs", response_model=list[FaqOut], summary="FAQs", responses=_AUTH)
def list_faqs(_user: CurrentUserDep, service: ExperienceServiceDep) -> list[FaqOut]:
    return service.faqs()


# ---- Customer ------------------------------------------------------------------------


@router.get(
    "/coupons",
    response_model=list[AvailableCouponOut],
    summary="Coupons I can still use",
    responses=_AUTH,
)
def available_coupons(customer: CustomerDep, service: CouponServiceDep) -> list[AvailableCouponOut]:
    return service.available_for(customer.id)


@router.get(
    "/payments",
    response_model=list[PaymentHistoryItem],
    summary="My payment history, newest first",
    responses=_AUTH,
)
def payment_history(
    customer: CustomerDep, service: ExperienceServiceDep
) -> list[PaymentHistoryItem]:
    return service.payment_history(customer)


@router.get(
    "/vehicles/{vehicle_id}/history",
    response_model=VehicleHistoryOut,
    summary="Service history of one of my vehicles",
    responses={**_AUTH, **_MISSING},
)
def vehicle_history(
    vehicle_id: UUID, customer: CustomerDep, service: ExperienceServiceDep
) -> VehicleHistoryOut:
    return service.vehicle_history(customer, vehicle_id)


@router.get(
    "/addresses", response_model=list[AddressOut], summary="My saved addresses", responses=_AUTH
)
def list_addresses(customer: CustomerDep, service: ExperienceServiceDep) -> list[AddressOut]:
    return service.addresses(customer)


@router.post(
    "/addresses",
    response_model=AddressOut,
    status_code=status.HTTP_201_CREATED,
    summary="Save an address",
    responses={**_AUTH, 409: {"description": "The limit of 10 addresses is reached"}},
)
def add_address(
    payload: AddressCreate, customer: CustomerDep, service: ExperienceServiceDep
) -> AddressOut:
    return service.create_address(customer, payload)


@router.patch(
    "/addresses/{address_id}",
    response_model=AddressOut,
    summary="Change a saved address",
    responses={**_AUTH, **_MISSING},
)
def change_address(
    address_id: UUID,
    payload: AddressUpdate,
    customer: CustomerDep,
    service: ExperienceServiceDep,
) -> AddressOut:
    return service.update_address(customer, address_id, payload)


@router.delete(
    "/addresses/{address_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    summary="Remove a saved address",
    responses={**_AUTH, **_MISSING},
)
def remove_address(
    address_id: UUID, customer: CustomerDep, service: ExperienceServiceDep
) -> Response:
    service.delete_address(customer, address_id)
    return _no_content()


@router.get(
    "/reminders",
    response_model=list[ReminderOut],
    summary="My maintenance reminders",
    responses=_AUTH,
)
def list_reminders(customer: CustomerDep, service: ExperienceServiceDep) -> list[ReminderOut]:
    return service.reminders(customer)


@router.post(
    "/reminders",
    response_model=ReminderOut,
    status_code=status.HTTP_201_CREATED,
    summary="Add a maintenance reminder for one of my vehicles",
    responses={**_AUTH, **_MISSING, 409: {"description": "Too many reminders"}},
)
def add_reminder(
    payload: ReminderCreate, customer: CustomerDep, service: ExperienceServiceDep
) -> ReminderOut:
    return service.create_reminder(customer, payload)


@router.patch(
    "/reminders/{reminder_id}",
    response_model=ReminderOut,
    summary="Change a reminder",
    responses={**_AUTH, **_MISSING},
)
def change_reminder(
    reminder_id: UUID,
    payload: ReminderUpdate,
    customer: CustomerDep,
    service: ExperienceServiceDep,
) -> ReminderOut:
    return service.update_reminder(customer, reminder_id, payload)


@router.post(
    "/reminders/{reminder_id}/complete",
    response_model=ReminderOut,
    summary="Mark a reminder as done",
    responses={**_AUTH, **_MISSING},
)
def complete_reminder(
    reminder_id: UUID, customer: CustomerDep, service: ExperienceServiceDep
) -> ReminderOut:
    return service.set_reminder_done(customer, reminder_id, True)


@router.post(
    "/reminders/{reminder_id}/reopen",
    response_model=ReminderOut,
    summary="Mark a completed reminder as not done",
    responses={**_AUTH, **_MISSING},
)
def reopen_reminder(
    reminder_id: UUID, customer: CustomerDep, service: ExperienceServiceDep
) -> ReminderOut:
    return service.set_reminder_done(customer, reminder_id, False)


@router.delete(
    "/reminders/{reminder_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    summary="Delete a reminder",
    responses={**_AUTH, **_MISSING},
)
def remove_reminder(
    reminder_id: UUID, customer: CustomerDep, service: ExperienceServiceDep
) -> Response:
    service.delete_reminder(customer, reminder_id)
    return _no_content()


# ---- Admin: banners ------------------------------------------------------------------


@admin_router.get(
    "/banners", response_model=list[BannerOut], summary="All banners", responses=_ADMIN
)
def admin_banners(_admin: AdminDep, service: ExperienceServiceDep) -> list[BannerOut]:
    return service.banners_admin()


@admin_router.post(
    "/banners",
    response_model=BannerOut,
    status_code=status.HTTP_201_CREATED,
    summary="Create a banner",
    responses=_ADMIN,
)
def admin_create_banner(
    payload: BannerCreate, admin: AdminDep, service: ExperienceServiceDep
) -> BannerOut:
    return service.create_banner(admin, payload)


@admin_router.patch(
    "/banners/{banner_id}",
    response_model=BannerOut,
    summary="Change a banner",
    responses={**_ADMIN, 404: {"description": "No such banner"}},
)
def admin_update_banner(
    banner_id: UUID, payload: BannerUpdate, admin: AdminDep, service: ExperienceServiceDep
) -> BannerOut:
    return service.update_banner(admin, banner_id, payload)


@admin_router.delete(
    "/banners/{banner_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    summary="Delete a banner",
    responses={**_ADMIN, 404: {"description": "No such banner"}},
)
def admin_delete_banner(
    banner_id: UUID, admin: AdminDep, service: ExperienceServiceDep
) -> Response:
    service.delete_banner(admin, banner_id)
    return _no_content()


# ---- Admin: FAQs ---------------------------------------------------------------------


@admin_router.get("/faqs", response_model=list[FaqOut], summary="All FAQs", responses=_ADMIN)
def admin_faqs(_admin: AdminDep, service: ExperienceServiceDep) -> list[FaqOut]:
    return service.faqs_admin()


@admin_router.post(
    "/faqs",
    response_model=FaqOut,
    status_code=status.HTTP_201_CREATED,
    summary="Create an FAQ",
    responses=_ADMIN,
)
def admin_create_faq(payload: FaqCreate, admin: AdminDep, service: ExperienceServiceDep) -> FaqOut:
    return service.create_faq(admin, payload)


@admin_router.patch(
    "/faqs/{faq_id}",
    response_model=FaqOut,
    summary="Change an FAQ",
    responses={**_ADMIN, 404: {"description": "No such FAQ"}},
)
def admin_update_faq(
    faq_id: UUID, payload: FaqUpdate, admin: AdminDep, service: ExperienceServiceDep
) -> FaqOut:
    return service.update_faq(admin, faq_id, payload)


@admin_router.delete(
    "/faqs/{faq_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    summary="Delete an FAQ",
    responses={**_ADMIN, 404: {"description": "No such FAQ"}},
)
def admin_delete_faq(faq_id: UUID, admin: AdminDep, service: ExperienceServiceDep) -> Response:
    service.delete_faq(admin, faq_id)
    return _no_content()
