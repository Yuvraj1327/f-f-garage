-- =============================================================================
-- TEST-ONLY. Profile photos: only the backend (service role) can set avatar_url;
-- API users cannot set their own, anybody else's, or an arbitrary link, and the
-- existing own-profile rules still hold.
-- Fixtures come from 01_rls_and_constraints_test.sql:
--   cust_a 1111..., cust_b 2222..., admin1 5555...
-- =============================================================================
\set ON_ERROR_STOP on
\set QUIET on

-- The backend (service role) saves and clears a photo link.
begin;
select test_helpers.as_user('11111111-1111-1111-1111-111111111111', 'service_role');
select test_helpers.expect_rows_affected(
  $q$update public.profiles
     set avatar_url = 'https://proj.supabase.co/storage/v1/object/public/profile-photos/11111111-1111-1111-1111-111111111111/abc.jpg'
     where id = '11111111-1111-1111-1111-111111111111'$q$, 1,
  'the backend can save a profile photo link');
select test_helpers.expect_rows_affected(
  $q$update public.profiles set avatar_url = null where id = '11111111-1111-1111-1111-111111111111'$q$, 1,
  'the backend can remove a profile photo link');
select test_helpers.expect_error(
  $q$update public.profiles set avatar_url = 'http://insecure.test/a.jpg' where id = '11111111-1111-1111-1111-111111111111'$q$,
  '23514', 'a photo link must be https');
select test_helpers.expect_error(
  $q$update public.profiles set avatar_url = 'javascript:alert(1)' where id = '11111111-1111-1111-1111-111111111111'$q$,
  '23514', 'a photo link cannot be a script');
select test_helpers.expect_error(
  $q$update public.profiles set avatar_url = 'https://x.test/' || repeat('a', 500) where id = '11111111-1111-1111-1111-111111111111'$q$,
  '23514', 'a photo link has a length limit');
reset role;
rollback;

-- A customer cannot write the photo column directly (column grant)...
begin;
select test_helpers.as_user('11111111-1111-1111-1111-111111111111');
select test_helpers.expect_error(
  $q$update public.profiles set avatar_url = 'https://evil.test/track.png' where id = auth.uid()$q$,
  '42501', 'a customer cannot set their own photo link directly');
select test_helpers.expect_error(
  $q$update public.profiles set avatar_url = 'https://evil.test/track.png' where id = '22222222-2222-2222-2222-222222222222'$q$,
  '42501', 'a customer cannot set someone else''s photo link');
-- ...yet editing their own name still works, and someone else's still does nothing.
select test_helpers.expect_rows_affected(
  $q$update public.profiles set full_name = 'Alice Photo' where id = auth.uid()$q$, 1,
  'a customer can still edit their own name');
select test_helpers.expect_rows_affected(
  $q$update public.profiles set full_name = 'Hacked' where id = '22222222-2222-2222-2222-222222222222'$q$, 0,
  'a customer still cannot edit another customer');
reset role;
rollback;

-- ...and the privileged-column trigger holds even if someone later grants the column.
begin;
grant update (avatar_url) on public.profiles to authenticated;
select test_helpers.as_user('11111111-1111-1111-1111-111111111111');
select test_helpers.expect_error(
  $q$update public.profiles set avatar_url = 'https://evil.test/track.png' where id = auth.uid()$q$,
  '42501', 'the trigger blocks the photo link even with a column grant');
reset role;
rollback;

-- An admin has no direct write access either; they use the backend like everyone else.
begin;
select test_helpers.as_user('55555555-5555-5555-5555-555555555555');
select test_helpers.expect_error(
  $q$update public.profiles set avatar_url = 'https://evil.test/a.png' where id = '22222222-2222-2222-2222-222222222222'$q$,
  '42501', 'an admin cannot set a customer''s photo link directly');
reset role;
rollback;

-- The anonymous role cannot even read photo links.
begin;
select test_helpers.as_user('00000000-0000-0000-0000-000000000000', 'anon');
select test_helpers.expect_error(
  $q$select avatar_url from public.profiles$q$, '42501', 'anon cannot read photo links');
reset role;
rollback;

-- A user reads their own photo link; another customer cannot.
begin;
update public.profiles set avatar_url = 'https://proj.supabase.co/storage/v1/object/public/profile-photos/x/y.png'
  where id = '22222222-2222-2222-2222-222222222222';
select test_helpers.as_user('11111111-1111-1111-1111-111111111111');
select test_helpers.expect_count(
  $q$select 1 from public.profiles where avatar_url is not null$q$, 0,
  'a customer cannot see another customer''s photo link');
reset role;
select test_helpers.as_user('22222222-2222-2222-2222-222222222222');
select test_helpers.expect_count(
  $q$select 1 from public.profiles where avatar_url is not null$q$, 1,
  'a customer sees their own photo link');
reset role;
rollback;
