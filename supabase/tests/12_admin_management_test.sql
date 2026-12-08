-- =============================================================================
-- TEST-ONLY. Admin management: reviews, admin notifications, customers, revenue
-- analytics, refunds and reports. Reuses the fixtures and helpers of files 01,
-- 04, 05 and 06 (customers 1111 Alice / 2222 Bob / 6666 inactive, drivers
-- 3333/4444, admin 5555).
-- =============================================================================
\set ON_ERROR_STOP on
\set QUIET on

-- A booking that is paid, assigned and finished.
create or replace function test_helpers.mk_completed(p_customer uuid, p_start text, p_end text, p_day int)
returns uuid language plpgsql as $$
declare v_b uuid := test_helpers.mk_paid(p_customer, p_start, p_end, p_day);
        d1 uuid := '33333333-3333-3333-3333-333333333333';
begin
  perform test_helpers.assign(v_b, d1);
  perform test_helpers.drive(v_b, d1, 'on_the_way');
  perform test_helpers.drive(v_b, d1, 'in_progress');
  perform test_helpers.drive(v_b, d1, 'completed');
  return v_b;
end $$;
-- Yes/no checks read better as booleans.
create or replace function test_helpers.expect_eq(p_actual boolean, p_expected text, p_label text)
returns void language sql as $$ select test_helpers.expect_eq(p_actual::text, p_expected, p_label) $$;
grant execute on all functions in schema test_helpers to public;

-- -----------------------------------------------------------------------------
-- Reviews: rules in the database
-- -----------------------------------------------------------------------------
begin;
do $$
declare
  alice uuid := '11111111-1111-1111-1111-111111111111';
  bob uuid := '22222222-2222-2222-2222-222222222222';
  v_open uuid := test_helpers.mk_paid(alice, '01:00', '02:00', 41);
  v_done uuid := test_helpers.mk_completed(alice, '03:00', '04:00', 41);
  v_done2 uuid := test_helpers.mk_completed(alice, '05:00', '06:00', 41);
begin
  perform test_helpers.expect_error(
    format('insert into public.reviews (booking_id, customer_id, rating) values (%L, %L, 5)', v_open, alice),
    '23514', 'a booking that is not completed cannot be reviewed');
  insert into public.reviews (booking_id, customer_id, rating, comment) values (v_done, alice, 5, 'Great service');
  raise notice 'PASS: a completed booking can be reviewed';
  perform test_helpers.expect_eq((select status from public.reviews where booking_id = v_done), 'published', 'a new review is published');
  perform test_helpers.expect_error(
    format('insert into public.reviews (booking_id, customer_id, rating) values (%L, %L, 4)', v_done, alice),
    '23505', 'a booking has at most one review');
  perform test_helpers.expect_error(
    format('insert into public.reviews (booking_id, customer_id, rating) values (%L, %L, 4)', v_done2, bob),
    '23503', 'only the booking''s own customer can review it');
  perform test_helpers.expect_error(
    format('insert into public.reviews (booking_id, customer_id, rating) values (%L, %L, 6)', v_done2, alice),
    '23514', 'a rating is 1 to 5');
  perform test_helpers.expect_error(
    format('insert into public.reviews (booking_id, customer_id, rating, comment) values (%L, %L, 3, %L)', v_done2, alice, '   '),
    '23514', 'a comment cannot be blank');
end $$;
rollback;

-- Reviews: row level security
begin;
do $$
declare
  alice uuid := '11111111-1111-1111-1111-111111111111';
  v_done uuid := test_helpers.mk_completed(alice, '03:00', '04:00', 42);
begin
  insert into public.reviews (booking_id, customer_id, rating, comment) values (v_done, alice, 4, 'Good');
  perform set_config('test.review_booking', v_done::text, true);
end $$;

select test_helpers.as_user('11111111-1111-1111-1111-111111111111');
select test_helpers.expect_count('select 1 from public.reviews', 1, 'a customer sees their own review');
select test_helpers.expect_error(
  $q$insert into public.reviews (booking_id, customer_id, rating) values (gen_random_uuid(), '11111111-1111-1111-1111-111111111111', 5)$q$,
  '42501', 'a customer cannot write reviews through the API');
select test_helpers.expect_error(
  $q$update public.reviews set status = 'hidden'$q$, '42501', 'a customer cannot moderate');
reset role;
select test_helpers.as_user('22222222-2222-2222-2222-222222222222');
select test_helpers.expect_count('select 1 from public.reviews', 0, 'another customer sees no one else''s review');
reset role;
select test_helpers.as_user('33333333-3333-3333-3333-333333333333');
select test_helpers.expect_count('select 1 from public.reviews', 0, 'a driver sees no reviews');
reset role;
select test_helpers.as_user('55555555-5555-5555-5555-555555555555');
select test_helpers.expect_count('select 1 from public.reviews', 1, 'an admin sees every review');
select test_helpers.expect_error(
  $q$update public.reviews set status = 'hidden'$q$, '42501', 'an admin moderates through the backend, not directly');
reset role;
select test_helpers.as_user('00000000-0000-0000-0000-00000000dead', 'anon');
select test_helpers.expect_error('select 1 from public.reviews', '42501', 'anonymous callers cannot read reviews');
reset role;
rollback;

-- -----------------------------------------------------------------------------
-- Admin notifications
-- -----------------------------------------------------------------------------
begin;
do $$
declare
  alice uuid := '11111111-1111-1111-1111-111111111111';
  admin uuid := '55555555-5555-5555-5555-555555555555';
  v_pending uuid := test_helpers.mk_booking(alice, '01:00', '02:00', 43);
  v_paid uuid;
  v_paid2 uuid;
  v_done uuid;
  v_pay uuid;
begin
  perform test_helpers.expect_eq(
    (select count(*)::text from public.notifications where kind like 'admin\_%' and booking_id = v_pending),
    '0', 'an unpaid booking tells admins nothing');

  v_paid := test_helpers.mk_paid(alice, '03:00', '04:00', 43);
  perform test_helpers.expect_eq(
    (select count(*)::text from public.notifications where user_id = admin and kind = 'admin_booking_paid' and booking_id = v_paid),
    '1', 'a paid booking notifies the admin');
  perform test_helpers.expect_eq(
    (select count(*)::text from public.notifications where user_id <> all (select id from public.profiles where role = 'admin') and kind like 'admin\_%'),
    '0', 'only admins ever get admin notifications');
  perform test_helpers.expect_eq(
    (select count(*)::text from public.notifications where kind like 'admin\_%' and booking_id = v_paid and user_id in (select id from public.profiles where role = 'admin' and not is_active)),
    '0', 'a disabled admin gets none');
  perform test_helpers.expect_eq(
    (select (count(*) = (select count(*) from public.profiles where role = 'admin' and is_active))::text
       from public.notifications where kind = 'admin_booking_paid' and booking_id = v_paid),
    'true', 'every active admin gets one');

  -- Cancelling a paid booking flags its payment and tells admins (twice: the
  -- cancellation and the payment that now needs a decision).
  update public.bookings set status = 'cancelled', cancelled_at = now() where id = v_paid;
  perform test_helpers.expect_eq(
    (select count(*)::text from public.notifications where user_id = admin and kind = 'admin_booking_cancelled' and booking_id = v_paid),
    '1', 'cancelling a paid booking notifies the admin');
  perform test_helpers.expect_eq(
    (select count(*)::text from public.notifications where user_id = admin and kind = 'admin_payment_review' and booking_id = v_paid),
    '1', 'a payment that needs review notifies the admin once');
  perform test_helpers.expect_eq(
    (select body from public.notifications where user_id = admin and kind = 'admin_payment_review' and booking_id = v_paid) like '%FF-%',
    'true', 'the review notice names the booking');

  -- Cancelling a booking nobody paid for is not news.
  update public.bookings set status = 'cancelled', cancelled_at = now() where id = v_pending;
  perform test_helpers.expect_eq(
    (select count(*)::text from public.notifications where kind like 'admin\_%' and booking_id = v_pending),
    '0', 'cancelling an unpaid booking tells admins nothing');

  -- Reviews
  v_done := test_helpers.mk_completed(alice, '05:00', '06:00', 43);
  insert into public.reviews (booking_id, customer_id, rating) values (v_done, alice, 2);
  perform test_helpers.expect_eq(
    (select title || '|' || body from public.notifications where user_id = admin and kind = 'admin_review_received' and booking_id = v_done) like 'New review|2-star review for FF-%',
    'true', 'a review notifies the admin with its rating');

  -- The customer's own list is untouched by any of it.
  perform test_helpers.expect_eq(
    (select count(*)::text from public.notifications where user_id = alice and kind like 'admin\_%'),
    '0', 'customers never see admin notices');
end $$;
rollback;

-- Marking read works for an admin exactly as for a customer.
begin;
do $$
declare
  alice uuid := '11111111-1111-1111-1111-111111111111';
  admin uuid := '55555555-5555-5555-5555-555555555555';
  v uuid := test_helpers.mk_paid(alice, '01:00', '02:00', 44);
begin
  perform test_helpers.expect_eq(
    (select count(*)::text from public.notifications where user_id = admin and read_at is null and kind = 'admin_booking_paid'),
    '1', 'the admin notice starts unread');
  perform test_helpers.expect_eq(
    (select updated::text from public.mark_notifications_read(admin, null)),
    (select count(*)::text from public.notifications where user_id = admin), 'mark all read touches the admin''s own rows');
  perform test_helpers.expect_eq(
    (select count(*)::text from public.notifications where user_id = alice and read_at is not null and kind like 'admin\_%'), '0', 'and no one else''s');
end $$;
rollback;

-- -----------------------------------------------------------------------------
-- Customers (two brand-new customers, so the fixtures' own bookings do not matter)
-- -----------------------------------------------------------------------------
begin;
insert into auth.users (id, email, raw_user_meta_data) values
  ('aaaaaaaa-0000-0000-0000-00000000000c', 'carol@example.com', '{"full_name":"Carol Test"}'),
  ('aaaaaaaa-0000-0000-0000-00000000000d', 'dave@example.com', '{"full_name":"Dave Test"}');
update public.profiles set phone = '+919811122233' where id = 'aaaaaaaa-0000-0000-0000-00000000000c';
do $$
declare
  alice uuid := '11111111-1111-1111-1111-111111111111';
  carol uuid := 'aaaaaaaa-0000-0000-0000-00000000000c';
  dave uuid := 'aaaaaaaa-0000-0000-0000-00000000000d';
  v_done uuid := test_helpers.mk_completed(carol, '01:00', '02:00', 45);
  v_open uuid := test_helpers.mk_booking(carol, '03:00', '04:00', 45);
  v_pay uuid;
  r record;
begin
  select id into v_pay from public.payments where booking_id = v_done;
  perform public.record_payment_refund(v_pay, 100, 'Partial refund', '55555555-5555-5555-5555-555555555555');

  select * into r from public.admin_customer_list(p_id => carol);
  perform test_helpers.expect_eq(r.bookings_count::text, '2', 'a customer''s bookings are counted');
  perform test_helpers.expect_eq(r.completed_count::text, '1', 'completed bookings are counted');
  perform test_helpers.expect_eq(r.total_spent::text, '399.00', 'spending is what was paid minus what was refunded');
  perform test_helpers.expect_eq(r.full_name, 'Carol Test', 'the name comes from the profile');
  perform test_helpers.expect_eq(r.phone, '+919811122233', 'and the phone');
  if r.last_booking_at is null then raise exception 'FAIL: last booking missing'; end if;
  raise notice 'PASS: the last booking time is reported';

  select * into r from public.admin_customer_list(p_id => dave);
  perform test_helpers.expect_eq(r.bookings_count::text, '0', 'a customer with no bookings has zero');
  perform test_helpers.expect_eq(r.total_spent::text, '0', 'and has spent nothing');
  if r.last_booking_at is not null then raise exception 'FAIL: no booking, no last booking'; end if;
  raise notice 'PASS: no last booking time without bookings';
  perform test_helpers.expect_eq((select count(*)::text from public.admin_customer_list(p_id => gen_random_uuid())), '0', 'an unknown id finds nobody');
  perform test_helpers.expect_eq((select count(*)::text from public.admin_customer_list(p_id => '55555555-5555-5555-5555-555555555555')), '0', 'an admin is not a customer');
  perform test_helpers.expect_eq((select count(*)::text from public.admin_customer_list(p_id => '33333333-3333-3333-3333-333333333333')), '0', 'a driver is not a customer');

  perform test_helpers.expect_eq(
    (select count(*)::text from public.admin_customer_list(p_limit => 100) where id in (select id from public.profiles where role <> 'customer')),
    '0', 'drivers and admins are not in the list');
  perform test_helpers.expect_eq(
    (select string_agg(full_name, ',') from public.admin_customer_list(p_q => 'test', p_has_bookings => true, p_limit => 100)),
    'Carol Test', 'filter: with bookings');
  perform test_helpers.expect_eq(
    (select string_agg(full_name, ',') from public.admin_customer_list(p_q => 'test', p_has_bookings => false, p_limit => 100)),
    'Dave Test', 'filter: without bookings');
  perform test_helpers.expect_eq(
    (select string_agg(full_name, ',') from public.admin_customer_list(p_active => false, p_limit => 100)),
    'Old Customer', 'filter: inactive accounts');
  perform test_helpers.expect_eq(
    (select count(*)::text from public.admin_customer_list(p_active => true, p_limit => 100) where full_name = 'Old Customer'),
    '0', 'filter: active accounts exclude inactive ones');
  perform test_helpers.expect_eq(
    (select string_agg(full_name, ',') from public.admin_customer_list(p_q => 'CAROL')), 'Carol Test', 'search by name, any case');
  perform test_helpers.expect_eq(
    (select string_agg(full_name, ',') from public.admin_customer_list(p_q => 'dave@example')), 'Dave Test', 'search by e-mail');
  perform test_helpers.expect_eq(
    (select string_agg(full_name, ',') from public.admin_customer_list(p_q => '98111 2')), null, 'a number with a space matches nothing (searched as typed)');
  perform test_helpers.expect_eq(
    (select string_agg(full_name, ',') from public.admin_customer_list(p_q => '9811122')), 'Carol Test', 'search by phone');
  perform test_helpers.expect_eq(
    (select count(*)::text from public.admin_customer_list(p_q => '%')), '0', 'a % in the search is text, not a wildcard');
  perform test_helpers.expect_eq(
    (select count(*)::text from public.admin_customer_list(p_q => '_')), '0', 'a _ in the search is text, not a wildcard');
  perform test_helpers.expect_eq(
    (select full_name from public.admin_customer_list(p_sort => 'bookings', p_limit => 1)), 'Carol Test', 'sort by bookings');
  perform test_helpers.expect_eq(
    (select string_agg(full_name, ',' order by n) from (select full_name, row_number() over () n from public.admin_customer_list(p_sort => 'spent', p_limit => 2)) s),
    'Alice A,Carol Test', 'sort by spend');
  perform test_helpers.expect_eq(
    (select string_agg(full_name, ',' order by n) from (select full_name, row_number() over () n from public.admin_customer_list(p_sort => 'name', p_limit => 100)) s),
    'Alice A,Bob B,Carol Test,Dave Test,Old Customer', 'sort by name');
  perform test_helpers.expect_eq(
    (select total_count::text from public.admin_customer_list(p_limit => 1)),
    (select count(*)::text from public.profiles where role = 'customer'), 'the total ignores the page size');
  perform test_helpers.expect_eq(
    (select count(*)::text from public.admin_customer_list(p_limit => 1, p_offset => 50)), '0', 'a page past the end is empty');
  perform test_helpers.expect_eq(
    (select count(*)::text from (select id from public.admin_customer_list(p_limit => 2, p_offset => 0) union select id from public.admin_customer_list(p_limit => 2, p_offset => 2)) s), '4', 'pages do not overlap');
end $$;
rollback;

-- -----------------------------------------------------------------------------
-- Revenue analytics and the dashboard agree, and refunds are subtracted
-- -----------------------------------------------------------------------------
begin;
do $$
declare
  alice uuid := '11111111-1111-1111-1111-111111111111';
  v_a uuid := test_helpers.mk_paid(alice, '01:00', '02:00', 46);
  v_b uuid := test_helpers.mk_paid(alice, '03:00', '04:00', 46);
  v_pay uuid;
  dash record;
  tot_collected numeric;
  tot_refunded numeric;
begin
  select id into v_pay from public.payments where booking_id = v_a;
  perform public.record_payment_refund(v_pay, 150, null, '55555555-5555-5555-5555-555555555555');
  -- Push one payment into last month so the groupings differ. A paid payment is
  -- locked by a trigger; switch the triggers off for this one test edit.
  set local session_replication_role = replica;
  update public.payments set paid_at = (date_trunc('month', now()) - interval '10 days')
   where booking_id = v_b;
  set local session_replication_role = origin;

  select * into dash from public.admin_dashboard_summary();
  select coalesce(sum(collected), 0), coalesce(sum(refunded), 0)
    into tot_collected, tot_refunded
    from public.admin_revenue_series(current_date - 400, current_date + 1, 'day');
  perform test_helpers.expect_eq(tot_collected::text, dash.collected::text, 'daily totals add up to the dashboard''s collected money');
  perform test_helpers.expect_eq(tot_refunded::text, dash.refunded::text, 'daily totals add up to the dashboard''s refunds');

  select coalesce(sum(collected), 0) into tot_collected
    from public.admin_revenue_series(current_date - 400, current_date + 1, 'month');
  perform test_helpers.expect_eq(tot_collected::text, dash.collected::text, 'monthly totals add up too');
  select coalesce(sum(collected), 0) into tot_collected
    from public.admin_revenue_series(current_date - 400, current_date + 1, 'week');
  perform test_helpers.expect_eq(tot_collected::text, dash.collected::text, 'weekly totals add up too');

  perform test_helpers.expect_eq(
    (select count(*)::text from public.admin_revenue_series(current_date, current_date, 'day') where refunded = 150),
    '1', 'today holds the refund recorded today');
  perform test_helpers.expect_eq(
    (select bucket = date_trunc('week', bucket::timestamp)::date from public.admin_revenue_series(current_date, current_date, 'week')),
    'true', 'a week starts on Monday');
  perform test_helpers.expect_eq(
    (select bucket = date_trunc('month', bucket::timestamp)::date from public.admin_revenue_series(current_date, current_date, 'month')),
    'true', 'a month starts on the 1st');
  perform test_helpers.expect_eq(
    (select count(*)::text from public.admin_revenue_series(current_date + 5, current_date + 9, 'day')),
    '0', 'an empty range has no buckets');
  perform test_helpers.expect_eq(
    (select count(*)::text from public.admin_revenue_series(current_date - 400, current_date + 1, 'day') where payments = 0 and refunds = 0),
    '0', 'only buckets with money are returned');
  perform test_helpers.expect_eq(
    (select sum(payments)::text from public.admin_revenue_series(current_date - 400, current_date + 1, 'day')),
    (select count(*)::text from public.payments where status = 'successful'), 'payments are counted');
end $$;
rollback;

-- -----------------------------------------------------------------------------
-- Refund list
-- -----------------------------------------------------------------------------
begin;
do $$
declare
  alice uuid := '11111111-1111-1111-1111-111111111111';
  admin uuid := '55555555-5555-5555-5555-555555555555';
  v_a uuid := test_helpers.mk_paid(alice, '01:00', '02:00', 47);
  v_b uuid := test_helpers.mk_paid(alice, '03:00', '04:00', 47);
  pa uuid;
  pb uuid;
  n_a bigint;
  r record;
begin
  select id into pa from public.payments where booking_id = v_a;
  select id into pb from public.payments where booking_id = v_b;
  select booking_number into n_a from public.bookings where id = v_a;
  perform public.record_payment_refund(pa, 100, 'Customer asked', admin);
  perform public.record_payment_refund(pa, 399, 'Rest of it', admin);
  perform public.record_payment_refund(pb, 50, null, admin);

  perform test_helpers.expect_eq((select count(*)::text from public.admin_refund_list(p_limit => 100) where booking_id in (v_a, v_b)), '3', 'every recorded refund is listed');
  perform test_helpers.expect_eq(
    (select string_agg(coverage, ',' order by amount) from public.admin_refund_list(p_limit => 100) where booking_id = v_a),
    'full,full', 'refunds that add up to the whole payment are full');
  perform test_helpers.expect_eq(
    (select coverage from public.admin_refund_list(p_limit => 100) where booking_id = v_b), 'partial', 'a part-refunded payment is partial');
  select * into r from public.admin_refund_list(p_q => 'FF-' || lpad(n_a::text, 6, '0')) limit 1;
  perform test_helpers.expect_eq(r.booking_id::text, v_a::text, 'search by booking code finds its refunds');
  perform test_helpers.expect_eq(r.booking_number::text, n_a::text, 'the booking number is reported');
  perform test_helpers.expect_eq(r.payment_amount::text, '499.00', 'the payment amount is reported');
  perform test_helpers.expect_eq(r.payment_status, 'successful', 'the payment status is reported');
  perform test_helpers.expect_eq(r.customer_name, 'Alice A', 'the customer is named');
  perform test_helpers.expect_eq(
    (select count(*)::text from public.admin_refund_list(p_q => n_a::text, p_limit => 100) where booking_id = v_a), '2', 'a bare number works too');
  perform test_helpers.expect_eq(
    (select count(*)::text from public.admin_refund_list(p_q => 'zzz-nobody')), '0', 'no match, no rows');
  perform test_helpers.expect_eq(
    (select count(*)::text from public.admin_refund_list(p_from => current_date + 1, p_limit => 100)), '0', 'the date filter excludes earlier refunds');
  perform test_helpers.expect_eq(
    (select count(*)::text from public.admin_refund_list(p_from => current_date, p_to => current_date, p_limit => 100) where booking_id in (v_a, v_b)), '3', 'the date filter includes today');
  perform test_helpers.expect_eq(
    (select total_count::text from public.admin_refund_list(p_limit => 1)),
    (select count(*)::text from public.payment_refunds), 'the total ignores the page size');
  perform test_helpers.expect_eq(
    (select sum(amount)::text from public.admin_refund_list(p_limit => 1000)),
    (select sum(amount)::text from public.payment_refunds), 'listed amounts equal the recorded ones');
  perform test_helpers.expect_eq(
    (select total_amount::text from public.admin_refund_list(p_limit => 1)),
    (select sum(amount)::text from public.payment_refunds), 'the amount total ignores the page size');
end $$;
rollback;

-- -----------------------------------------------------------------------------
-- Reports
-- -----------------------------------------------------------------------------
begin;
do $$
declare
  alice uuid := '11111111-1111-1111-1111-111111111111';
  d1 uuid := '33333333-3333-3333-3333-333333333333';
  v_done uuid := test_helpers.mk_completed(alice, '01:00', '02:00', 48);
  v_open uuid := test_helpers.mk_booking(alice, '03:00', '04:00', 48);
  v_pay uuid;
  r record;
begin
  select id into v_pay from public.payments where booking_id = v_done;
  perform public.record_payment_refund(v_pay, 99, null, '55555555-5555-5555-5555-555555555555');

  perform test_helpers.expect_eq(
    (select count(*)::text from public.admin_report_bookings(current_date + 48, current_date + 48, 100)), '2',
    'the bookings report lists the bookings of the days asked for');
  perform test_helpers.expect_eq(
    (select count(*)::text from public.admin_report_bookings(current_date + 49, current_date + 60, 100)), '0',
    'and nothing outside them');
  select * into r from public.admin_report_bookings(current_date + 48, current_date + 48, 100) where status = 'completed';
  perform test_helpers.expect_eq(r.paid_amount::text, '499.00', 'the report shows what was paid');
  perform test_helpers.expect_eq(r.refunded_amount::text, '99.00', 'and what was refunded');
  perform test_helpers.expect_eq(r.driver_name is not null, 'true', 'and the driver');
  perform test_helpers.expect_eq(r.total_count::text, '2', 'the row count is the total');
  perform test_helpers.expect_eq(
    (select count(*)::text from public.admin_report_bookings(current_date + 48, current_date + 48, 1)), '1', 'the row limit applies');
  perform test_helpers.expect_eq(
    (select total_count::text from public.admin_report_bookings(current_date + 48, current_date + 48, 1)), '2', 'but the total still counts every row');

  perform test_helpers.expect_eq(
    (select count(*)::text from public.admin_report_payments(current_date, current_date, 'Asia/Kolkata', 100) where kind = 'advance') ,
    (select count(*)::text from public.payments where (created_at at time zone 'Asia/Kolkata')::date = (now() at time zone 'Asia/Kolkata')::date and kind = 'advance'),
    'the payments report lists payments created in the range');
  perform test_helpers.expect_eq(
    (select refunded_amount::text from public.admin_report_payments(current_date, current_date, 'Asia/Kolkata', 100) where reference = (select provider_payment_id from public.payments where id = v_pay)),
    '99.00', 'and their refunds');

  select * into r from public.admin_report_drivers(current_date + 48, current_date + 48, 100) where login_id = 'driver01';
  perform test_helpers.expect_eq(r.jobs_assigned::text, '1', 'the drivers report counts a driver''s jobs');
  perform test_helpers.expect_eq(r.jobs_completed::text, '1', 'and the finished ones');
  perform test_helpers.expect_eq(r.completed_value::text, '499.00', 'and their value');
  perform test_helpers.expect_eq(
    (select jobs_assigned::text from public.admin_report_drivers(current_date + 48, current_date + 48, 100) where login_id = 'driver02'),
    '0', 'a driver without jobs is listed with zero');
end $$;
rollback;

-- -----------------------------------------------------------------------------
-- Reviews list and summary
-- -----------------------------------------------------------------------------
begin;
do $$
declare
  alice uuid := '11111111-1111-1111-1111-111111111111';
  v1 uuid := test_helpers.mk_completed(alice, '01:00', '02:00', 49);
  v2 uuid := test_helpers.mk_completed(alice, '03:00', '04:00', 49);
  v3 uuid := test_helpers.mk_completed(alice, '05:00', '06:00', 49);
  r record;
begin
  insert into public.reviews (booking_id, customer_id, rating, comment) values
    (v1, alice, 5, 'Excellent work'), (v2, alice, 2, 'Late arrival'), (v3, alice, 4, null);
  update public.reviews set status = 'hidden' where booking_id = v2;

  select * into r from public.admin_review_summary();
  perform test_helpers.expect_eq(r.total::text, '3', 'the summary counts every review');
  perform test_helpers.expect_eq(r.published::text, '2', 'published ones');
  perform test_helpers.expect_eq(r.hidden::text, '1', 'and hidden ones');
  perform test_helpers.expect_eq(r.average_rating::text, '4.50', 'the average is over published reviews only');
  perform test_helpers.expect_eq(r.by_rating->>'5', '1', 'and ratings are counted per star');
  perform test_helpers.expect_eq(r.by_rating->>'3', '0', 'with zero for stars nobody gave');

  perform test_helpers.expect_eq((select count(*)::text from public.admin_review_list()), '3', 'the list has every review');
  perform test_helpers.expect_eq((select count(*)::text from public.admin_review_list(p_status => 'hidden')), '1', 'filter by status');
  perform test_helpers.expect_eq((select count(*)::text from public.admin_review_list(p_rating => 5)), '1', 'filter by rating');
  perform test_helpers.expect_eq((select comment from public.admin_review_list(p_q => 'excellent')), 'Excellent work', 'search the comment');
  perform test_helpers.expect_eq((select count(*)::text from public.admin_review_list(p_q => '%')), '0', 'a % in the search is text');
  select * into r from public.admin_review_list(p_rating => 5);
  perform test_helpers.expect_eq(r.customer_name, 'Alice A', 'the list names the customer');
  perform test_helpers.expect_eq(r.service_name, 'General Service', 'and the service');
  perform test_helpers.expect_eq((select total_count::text from public.admin_review_list(p_limit => 1)), '3', 'the total ignores the page size');
end $$;
rollback;

-- -----------------------------------------------------------------------------
-- Only the backend can call the report functions
-- -----------------------------------------------------------------------------
do $$
declare
  f text;
begin
  foreach f in array array[
    'public.admin_customer_list(text, boolean, boolean, text, uuid, integer, integer)',
    'public.admin_review_list(text, integer, text, integer, integer)',
    'public.admin_review_summary()',
    'public.admin_revenue_series(date, date, text, text)',
    'public.admin_refund_list(text, date, date, text, integer, integer)',
    'public.admin_report_bookings(date, date, integer)',
    'public.admin_report_payments(date, date, text, integer)',
    'public.admin_report_drivers(date, date, integer)',
    'public.notify_admins(uuid, text, text, text)'
  ] loop
    if has_function_privilege('authenticated', f, 'execute') or has_function_privilege('anon', f, 'execute') then
      raise exception 'FAIL: % must not be callable by signed-in or anonymous users', f;
    end if;
    if f <> 'public.notify_admins(uuid, text, text, text)'
       and not has_function_privilege('service_role', f, 'execute') then
      raise exception 'FAIL: the backend must be able to call %', f;
    end if;
  end loop;
  raise notice 'PASS: only the service role can call the admin report functions';
end $$;
