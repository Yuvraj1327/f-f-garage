from fastapi import APIRouter, Request
from starlette.concurrency import run_in_threadpool

from app.api.auth import CurrentUserDep, SelfServiceDep
from app.api.deps import ProfileServiceDep
from app.core.errors import UnprocessableError
from app.schemas.profile import ProfileOut, ProfileUpdate
from app.services.image_storage import MAX_IMAGE_BYTES

router = APIRouter(prefix="/profiles", tags=["Profiles"])

_AUTH_RESPONSES = {
    401: {"description": "Missing, invalid or expired access token"},
    403: {"description": "Account disabled, or the role is not allowed"},
}


@router.get(
    "/me",
    response_model=ProfileOut,
    summary="Get my profile",
    responses=_AUTH_RESPONSES,
)
def read_my_profile(user: CurrentUserDep) -> ProfileOut:
    """The caller's own profile. Available to every active role; the mobile app uses the
    returned `role` to decide which area to show."""
    return user


@router.patch(
    "/me",
    response_model=ProfileOut,
    summary="Update my profile (customers and admins)",
    responses=_AUTH_RESPONSES,
)
def update_my_profile(
    changes: ProfileUpdate,
    user: SelfServiceDep,
    service: ProfileServiceDep,
) -> ProfileOut:
    """Customers and admins can change their own name and phone. Driver details are managed by
    an admin, and role / activation fields can never be changed here."""
    return service.update_own_profile(user, changes)


@router.post(
    "/me/photo",
    response_model=ProfileOut,
    summary="Upload or replace my profile photo (the request body is the image itself)",
    responses={**_AUTH_RESPONSES, 422: {"description": "Not a JPG/PNG/WebP picture, or too large"}},
)
async def upload_my_photo(
    request: Request, user: SelfServiceDep, service: ProfileServiceDep
) -> ProfileOut:
    """Send the raw picture bytes (Content-Type image/jpeg, image/png or image/webp, at most
    5 MB). The bytes themselves are checked. The picture is stored in the caller's own
    folder and its link is saved on the caller's own profile; there is no way to name
    another user or to supply a link."""
    declared = request.headers.get("content-length")
    if declared and declared.isdigit() and int(declared) > MAX_IMAGE_BYTES:
        raise UnprocessableError("The picture is too large (at most 5 MB)")
    data = bytearray()
    async for chunk in request.stream():
        data += chunk
        if len(data) > MAX_IMAGE_BYTES:
            raise UnprocessableError("The picture is too large (at most 5 MB)")
    return await run_in_threadpool(service.set_own_photo, user, bytes(data))


@router.delete(
    "/me/photo",
    response_model=ProfileOut,
    summary="Remove my profile photo",
    responses=_AUTH_RESPONSES,
)
def remove_my_photo(user: SelfServiceDep, service: ProfileServiceDep) -> ProfileOut:
    """Clears the caller's photo and deletes the stored file. Safe to repeat."""
    return service.remove_own_photo(user)
