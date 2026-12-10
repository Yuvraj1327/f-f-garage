-- =============================================================================
-- Profile photos
-- =============================================================================
-- What this adds
--   * public.profiles.avatar_url: the link to the user's profile picture.
--   * Storage bucket `profile-photos`: one folder per user (`<user id>/<random>.<ext>`).
--
-- Security model (same as the rest of the schema)
--   * Flutter talks only to FastAPI. FastAPI checks the picture really is a JPG, PNG
--     or WebP of an allowed size, stores it under the CALLER'S OWN folder and writes
--     the resulting link to the CALLER'S OWN profile row, using the service-role key.
--   * `authenticated` / `anon` get NO write access to `avatar_url`: it is not in the
--     column-level UPDATE grant (only full_name and phone are), and the privileged-
--     column trigger below rejects it too, so a future careless grant cannot open it.
--     This also means nobody can point their photo at an arbitrary web address.
--   * Storage: the bucket is public-READ (the app shows the picture from its link; file
--     names are 128-bit random, so links cannot be guessed), but there is NO insert /
--     update / delete policy for API roles, so only the backend can write or remove.
--     Signed-in users may also list/read objects in their own folder (admins: all).
-- =============================================================================

alter table public.profiles add column avatar_url text;

alter table public.profiles
  add constraint profiles_avatar_url_valid
  check (avatar_url is null or (avatar_url ~ '^https://' and char_length(avatar_url) <= 500));

comment on column public.profiles.avatar_url is
  'Link to the profile picture in the profile-photos bucket. Written only by the backend.';

-- -----------------------------------------------------------------------------
-- Privileged-column guard: avatar_url joins the columns API roles can never change.
-- (Replaces the function from the profiles migration; the trigger stays attached.)
-- -----------------------------------------------------------------------------
create or replace function public.protect_profile_privileged_columns()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if current_user in ('anon', 'authenticated') then
    if new.id is distinct from old.id
       or new.role is distinct from old.role
       or new.driver_login_id is distinct from old.driver_login_id
       or new.is_active is distinct from old.is_active
       or new.email is distinct from old.email
       or new.created_at is distinct from old.created_at
       or new.avatar_url is distinct from old.avatar_url then
      raise exception 'Not allowed to modify privileged profile columns'
        using errcode = '42501';
    end if;
  end if;
  return new;
end;
$$;

revoke all on function public.protect_profile_privileged_columns() from public, anon, authenticated;

-- -----------------------------------------------------------------------------
-- Storage. The `storage` schema only exists on Supabase, hence the checks.
-- -----------------------------------------------------------------------------
do $$
begin
  if to_regclass('storage.buckets') is not null then
    insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
    values ('profile-photos', 'profile-photos', true, 5242880,
            array['image/jpeg', 'image/png', 'image/webp'])
    on conflict (id) do nothing;
  end if;

  if to_regclass('storage.objects') is not null then
    -- Own folder (`<user id>/...`), or any folder for an admin. No write policies.
    execute $p$
      create policy profile_photos_read_own
        on storage.objects for select to authenticated
        using (
          bucket_id = 'profile-photos'
          and (
            (storage.foldername(name))[1] = (select auth.uid())::text
            or (select public.is_admin())
          )
        )
    $p$;
  end if;
end
$$;
