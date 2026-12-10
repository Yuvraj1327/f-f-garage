"""Profile photos through the real HTTP stack: who may upload, what is accepted, that a
user can only ever change their own photo, and that nothing is left behind in storage."""

import pytest
from fastapi.testclient import TestClient

from app.api.deps import get_profile_repository, get_profile_service
from app.core.errors import ServiceUnavailableError
from app.domain.enums import UserRole
from app.main import create_app
from app.services.image_storage import MAX_IMAGE_BYTES
from app.services.profile_service import ProfileService
from tests.conftest import CONFIGURED_SUPABASE, make_settings
from tests.fakes import FakeProfileRepository, make_profile
from tests.fakes_catalog import FakeImageStorage
from tests.jwt_helpers import HS256_SECRET, make_token

SETTINGS = make_settings(**CONFIGURED_SUPABASE, supabase_jwt_secret=HS256_SECRET)
ISSUER = f"{SETTINGS.supabase_url}/auth/v1"
URL = "/api/v1/profiles/me/photo"

JPEG = b"\xff\xd8\xff\xe0" + b"\x00" * 64
PNG = b"\x89PNG\r\n\x1a\n" + b"\x00" * 64
WEBP = b"RIFF\x00\x00\x00\x00WEBPVP8 " + b"\x00" * 32


def bearer(profile_id) -> dict[str, str]:
    token = make_token(HS256_SECRET, algorithm="HS256", issuer=ISSUER, sub=str(profile_id))
    return {"Authorization": f"Bearer {token}"}


def image(content_type: str = "image/jpeg") -> dict[str, str]:
    return {"Content-Type": content_type}


@pytest.fixture
def world():
    customer = make_profile(UserRole.CUSTOMER, full_name="Alice")
    other = make_profile(UserRole.CUSTOMER, full_name="Bob")
    admin = make_profile(UserRole.ADMIN)
    driver = make_profile(UserRole.DRIVER)
    repo = FakeProfileRepository(customer, other, admin, driver)
    storage = FakeImageStorage(bucket="profile-photos")

    app = create_app(SETTINGS)
    app.dependency_overrides[get_profile_repository] = lambda: repo
    app.dependency_overrides[get_profile_service] = lambda: ProfileService(repo, storage)

    class World:
        pass

    w = World()
    w.client = TestClient(app)
    w.repo, w.storage = repo, storage
    w.customer, w.other, w.admin, w.driver = customer, other, admin, driver
    return w


def avatar_of(world, profile) -> str | None:
    return world.repo.rows[str(profile.id)].avatar_url


# ---- Upload ----------------------------------------------------------------------


@pytest.mark.parametrize(
    ("data", "content_type", "ext"),
    [(JPEG, "image/jpeg", "jpg"), (PNG, "image/png", "png"), (WEBP, "image/webp", "webp")],
)
def test_a_customer_uploads_a_photo_into_their_own_folder(world, data, content_type, ext) -> None:
    response = world.client.post(
        URL, content=data, headers={**bearer(world.customer.id), **image(content_type)}
    )
    assert response.status_code == 200
    url = response.json()["avatar_url"]
    assert url.startswith(f"{world.storage.PREFIX}{world.customer.id}/")
    assert url.endswith(f".{ext}")
    assert world.storage.files[url] == data
    # Saved on the profile, and returned again by GET /me.
    assert avatar_of(world, world.customer) == url
    me = world.client.get("/api/v1/profiles/me", headers=bearer(world.customer.id)).json()
    assert me["avatar_url"] == url


def test_an_admin_can_upload_their_own_photo(world) -> None:
    response = world.client.post(
        URL, content=PNG, headers={**bearer(world.admin.id), **image("image/png")}
    )
    assert response.status_code == 200
    assert response.json()["avatar_url"].startswith(f"{world.storage.PREFIX}{world.admin.id}/")


def test_the_type_comes_from_the_bytes_not_the_header_or_name(world) -> None:
    response = world.client.post(
        URL, content=PNG, headers={**bearer(world.customer.id), **image("image/jpeg")}
    )
    assert response.status_code == 200
    assert response.json()["avatar_url"].endswith(".png")


def test_replacing_a_photo_deletes_the_old_file(world) -> None:
    headers = {**bearer(world.customer.id), **image()}
    first = world.client.post(URL, content=JPEG, headers=headers).json()["avatar_url"]
    second = world.client.post(URL, content=PNG, headers=headers).json()["avatar_url"]
    assert first != second
    assert first not in world.storage.files and first in world.storage.deleted
    assert list(world.storage.files) == [second]
    assert avatar_of(world, world.customer) == second


@pytest.mark.parametrize(
    "data",
    [b"", b"not an image at all", b"GIF89a" + b"\x00" * 40, b"<svg xmlns='x'></svg>"],
)
def test_anything_that_is_not_a_jpg_png_or_webp_is_rejected(world, data) -> None:
    response = world.client.post(URL, content=data, headers={**bearer(world.customer.id)})
    assert response.status_code == 422
    assert world.storage.files == {}
    assert avatar_of(world, world.customer) is None


def test_a_picture_over_the_size_limit_is_rejected(world) -> None:
    big = JPEG + b"\x00" * MAX_IMAGE_BYTES
    response = world.client.post(URL, content=big, headers={**bearer(world.customer.id)})
    assert response.status_code == 422
    assert world.storage.files == {}


# ---- Who may call it -------------------------------------------------------------


def test_no_token_is_401(world) -> None:
    assert world.client.post(URL, content=JPEG).status_code == 401
    assert world.client.delete(URL).status_code == 401
    assert world.storage.files == {}


def test_drivers_cannot_change_a_photo_here(world) -> None:
    """Driver accounts are managed by an admin, like their name and phone."""
    assert world.client.post(URL, content=JPEG, headers=bearer(world.driver.id)).status_code == 403
    assert world.client.delete(URL, headers=bearer(world.driver.id)).status_code == 403
    assert world.storage.files == {}


def test_a_disabled_account_cannot_upload(world) -> None:
    disabled = world.repo.add(make_profile(UserRole.CUSTOMER, is_active=False))
    assert world.client.post(URL, content=JPEG, headers=bearer(disabled.id)).status_code == 403


# ---- Users can only change their own photo ---------------------------------------


def test_a_user_cannot_target_someone_else(world) -> None:
    """The id comes from the token. Extra query/body hints are simply ignored."""
    response = world.client.post(
        f"{URL}?user_id={world.other.id}&id={world.other.id}",
        content=JPEG,
        headers=bearer(world.customer.id),
    )
    assert response.status_code == 200
    assert avatar_of(world, world.customer) is not None
    assert avatar_of(world, world.other) is None
    assert all(f"/{world.other.id}/" not in url for url in world.storage.files)
    assert [uid for uid, _ in world.repo.update_calls] == [str(world.customer.id)]


def test_deleting_only_touches_the_callers_own_photo(world) -> None:
    mine = world.client.post(URL, content=JPEG, headers=bearer(world.customer.id)).json()
    theirs = world.client.post(URL, content=PNG, headers=bearer(world.other.id)).json()
    response = world.client.delete(URL, headers=bearer(world.customer.id))
    assert response.status_code == 200
    assert response.json()["avatar_url"] is None
    assert mine["avatar_url"] not in world.storage.files
    assert avatar_of(world, world.other) == theirs["avatar_url"]
    assert theirs["avatar_url"] in world.storage.files


def test_a_link_cannot_be_supplied_through_the_profile_update(world) -> None:
    for body in ({"avatar_url": "https://evil.test/x.png"}, {"full_name": "Al", "avatar_url": "x"}):
        response = world.client.patch(
            "/api/v1/profiles/me", json=body, headers=bearer(world.customer.id)
        )
        assert response.status_code == 422
    assert avatar_of(world, world.customer) is None


# ---- Remove ----------------------------------------------------------------------


def test_removing_clears_the_link_and_the_file(world) -> None:
    uploaded = world.client.post(URL, content=JPEG, headers=bearer(world.customer.id))
    url = uploaded.json()["avatar_url"]
    response = world.client.delete(URL, headers=bearer(world.customer.id))
    assert response.status_code == 200
    assert response.json()["avatar_url"] is None
    assert avatar_of(world, world.customer) is None
    assert url not in world.storage.files


def test_removing_when_there_is_no_photo_is_fine(world) -> None:
    response = world.client.delete(URL, headers=bearer(world.customer.id))
    assert response.status_code == 200
    assert response.json()["avatar_url"] is None
    assert world.repo.update_calls == []


# ---- Failure handling ------------------------------------------------------------


def test_storage_down_is_a_503_and_changes_nothing(world) -> None:
    world.storage.fail = True
    response = world.client.post(URL, content=JPEG, headers=bearer(world.customer.id))
    assert response.status_code == 503
    assert avatar_of(world, world.customer) is None


def test_a_failed_save_does_not_leave_an_orphan_file(world) -> None:
    def broken(user_id, values):
        raise ServiceUnavailableError("Database is unavailable")

    world.repo.update = broken  # type: ignore[method-assign]
    response = world.client.post(URL, content=JPEG, headers=bearer(world.customer.id))
    assert response.status_code == 503
    assert world.storage.files == {}


def test_without_configured_storage_uploads_are_unavailable() -> None:
    customer = make_profile(UserRole.CUSTOMER)
    repo = FakeProfileRepository(customer)
    app = create_app(SETTINGS)
    app.dependency_overrides[get_profile_repository] = lambda: repo
    app.dependency_overrides[get_profile_service] = lambda: ProfileService(repo, None)
    response = TestClient(app).post(URL, content=JPEG, headers=bearer(customer.id))
    assert response.status_code == 503
    assert "secret" not in response.text.lower()
