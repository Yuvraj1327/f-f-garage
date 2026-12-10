import logging

from app.core.errors import NotFoundError, ServiceUnavailableError
from app.db.profile_repository import ProfileRepository
from app.schemas.profile import ProfileOut, ProfileUpdate
from app.services.image_storage import ImageStorage, check_image

logger = logging.getLogger(__name__)


class ProfileService:
    def __init__(self, profiles: ProfileRepository, photos: ImageStorage | None = None) -> None:
        self._profiles = profiles
        self._photos = photos

    def update_own_profile(self, user: ProfileOut, changes: ProfileUpdate) -> ProfileOut:
        """Only the caller's own row, and only the whitelisted fields."""
        updated = self._profiles.update(str(user.id), changes.to_update_values())
        if updated is None:
            raise NotFoundError("Profile not found")
        return updated

    # ---- Profile photo ---------------------------------------------------------------
    # The caller is always the authenticated user (never an id from the request), the
    # picture goes into that user's own folder, and the link is written to that user's own
    # row. A link can only come from our storage, never from the client.

    def set_own_photo(self, user: ProfileOut, data: bytes) -> ProfileOut:
        """Checks the picture, stores it, saves its link and removes the previous one."""
        storage = self._require_storage()
        content_type, extension = check_image(data)
        url = storage.upload_in(str(user.id), data, content_type, extension)
        try:
            updated = self._profiles.update(str(user.id), {"avatar_url": url})
        except Exception:
            storage.delete(url)  # never leave an orphan behind a failed save
            raise
        if updated is None:
            storage.delete(url)
            raise NotFoundError("Profile not found")
        self._delete_previous(storage, user.avatar_url, keep=url)
        logger.info("user %s changed their profile photo", user.id)
        return updated

    def remove_own_photo(self, user: ProfileOut) -> ProfileOut:
        """Clears the link, then deletes the file. Removing a photo that is not there is fine."""
        if not user.avatar_url:
            return user
        updated = self._profiles.update(str(user.id), {"avatar_url": None})
        if updated is None:
            raise NotFoundError("Profile not found")
        if self._photos is not None:
            self._delete_previous(self._photos, user.avatar_url, keep=None)
        logger.info("user %s removed their profile photo", user.id)
        return updated

    def _require_storage(self) -> ImageStorage:
        if self._photos is None:
            raise ServiceUnavailableError(
                "Profile pictures are not available right now",
                log_message="profile photo storage is not configured",
            )
        return self._photos

    @staticmethod
    def _delete_previous(storage: ImageStorage, old: str | None, keep: str | None) -> None:
        if old and old != keep and storage.owns(old):
            storage.delete(old)
