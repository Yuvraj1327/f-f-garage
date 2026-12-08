-- =============================================================================
-- Admin management: customers, reviews, revenue analytics, refunds, reports and
-- an admin notification feed.
--
-- Reuses what exists: profiles, bookings, payments, payment_refunds and the
-- notifications table. New tables: reviews only. Everything else is a read-only
-- SQL function (service role only; the backend checks the caller is an admin
-- before it calls any of them) or a trigger that writes admin notifications.
--
-- Money rules are NOT touched: collected = successful payments, refunded =
-- recorded refunds, net = the difference (the same as admin_dashboard_summary).
-- SAFE TO RERUN for the functions (create or replace); tables are created once.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Reviews. One per completed booking, written by the customer through the
--    backend; an admin publishes or hides it.
-- -----------------------------------------------------------------------------
create table public.reviews (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null,
  customer_id uuid not null,
  rating smallint not null check (rating between 1 and 5),
  comment text check (comment is null or (btrim(comment) <> '' and char_length(comment) <= 1000)),
  status text not null default 'published' check (status in ('published', 'hidden')),
  moderated_by uuid references public.profiles (id) on delete set null,
  moderated_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),

  -- One review per booking, and it must be written by that booking's customer.
  constraint reviews_booking_key unique (booking_id),
  constraint reviews_booking_customer_fk
    foreign key (booking_id, customer_id)
    references public.bookings (id, customer_id)
    on delete cascade
);

create index reviews_created_idx on public.reviews (created_at desc);
create index reviews_status_idx on public.reviews (status, created_at desc);
create index reviews_customer_idx on public.reviews (customer_id);

create trigger reviews_set_updated_at
  before update on public.reviews
  for each row execute function public.set_updated_at();

-- Only a completed booking can be reviewed, whatever path inserts the row.
create function public.reviews_require_completed()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if not exists (
    select 1 from public.bookings b where b.id = new.booking_id and b.status = 'completed'
  ) then
    raise exception 'Only a completed booking can be reviewed'
      using errcode = 'check_violation';
  end if;
  return new;
end;
$$;

create trigger reviews_only_completed
  before insert on public.reviews
  for each row execute function public.reviews_require_completed();

alter table public.reviews enable row level security;
revoke all on table public.reviews from anon, authenticated;
grant select on table public.reviews to authenticated;
grant all on table public.reviews to service_role;

-- Customers read their own review, admins read all. Nobody writes through the
-- API roles: the backend (service role) validates and writes.
create policy reviews_select_own
  on public.reviews for select to authenticated
  using (customer_id = (select auth.uid()) and (select public.current_user_role()) is not null);

create policy reviews_select_admin
  on public.reviews for select to authenticated
  using ((select public.is_admin()));

-- -----------------------------------------------------------------------------
-- 2. Admin notifications: the same notifications table, one row per active admin.
-- -----------------------------------------------------------------------------
alter table public.notifications drop constraint notifications_kind_known;
alter table public.notifications add constraint notifications_kind_known check (kind in (
  'booking_confirmed', 'payment_failed', 'driver_assigned', 'driver_changed',
  'driver_removed', 'driver_on_the_way', 'service_started', 'service_completed',
  'booking_cancelled', 'extra_charge_requested', 'refund_recorded',
  'admin_booking_paid', 'admin_booking_cancelled', 'admin_payment_review',
  'admin_review_received'
));

create function public.notify_admins(
  p_booking_id uuid,
  p_kind text,
  p_title text,
  p_body text
)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.notifications (user_id, booking_id, kind, title, body)
  select a.id, p_booking_id, p_kind, p_title, p_body
    from public.profiles a
   where a.role = 'admin' and a.is_active;
$$;

-- A booking was paid, or a paid booking was cancelled.
create function public.on_booking_status_notify_admins()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_label text := public.booking_label(new);
begin
  if new.status = 'confirmed' and old.status = 'pending_payment' then
    perform public.notify_admins(new.id, 'admin_booking_paid', 'New booking paid',
      v_label || ' is paid and needs a driver.');
  elsif new.status = 'cancelled' and old.status <> 'pending_payment' then
    -- A booking nobody paid for is not news; a paid one may need a refund.
    perform public.notify_admins(new.id, 'admin_booking_cancelled', 'Paid booking cancelled',
      v_label || ' was cancelled. Check whether a refund is due.');
  end if;
  return null;
end;
$$;

create trigger bookings_notify_admins
  after update of status on public.bookings
  for each row when (old.status is distinct from new.status)
  execute function public.on_booking_status_notify_admins();

-- A payment was flagged for a person to look at (refund due, amount mismatch...).
create function public.on_payment_review_notify_admins()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_booking public.bookings;
begin
  select * into v_booking from public.bookings where id = new.booking_id;
  perform public.notify_admins(new.booking_id, 'admin_payment_review', 'Payment needs review',
    'Payment for ' || public.booking_label(v_booking) || ': ' || new.review_reason);
  return null;
end;
$$;

create trigger payments_notify_admins_on_insert
  after insert on public.payments
  for each row when (new.needs_review)
  execute function public.on_payment_review_notify_admins();

create trigger payments_notify_admins_on_update
  after update of needs_review on public.payments
  for each row when (new.needs_review and not old.needs_review)
  execute function public.on_payment_review_notify_admins();

-- A customer reviewed a service.
create function public.on_review_notify_admins()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_booking public.bookings;
begin
  select * into v_booking from public.bookings where id = new.booking_id;
  perform public.notify_admins(new.booking_id, 'admin_review_received', 'New review',
    new.rating::text || '-star review for ' || public.booking_label(v_booking) || '.');
  return null;
end;
$$;

create trigger reviews_notify_admins
  after insert on public.reviews
  for each row execute function public.on_review_notify_admins();

revoke all on function public.reviews_require_completed() from public, anon, authenticated;
revoke all on function public.notify_admins(uuid, text, text, text) from public, anon, authenticated;
revoke all on function public.on_booking_status_notify_admins() from public, anon, authenticated;
revoke all on function public.on_payment_review_notify_admins() from public, anon, authenticated;
revoke all on function public.on_review_notify_admins() from public, anon, authenticated;

-- -----------------------------------------------------------------------------
-- 3. Customers: a page of customers with their booking and spending figures.
--    total_spent = successful payments - recorded refunds (same as the dashboard).
-- -----------------------------------------------------------------------------
create or replace function public.admin_customer_list(
  p_q text default null,
  p_active boolean default null,
  p_has_bookings boolean default null,
  p_sort text default 'newest',
  p_id uuid default null,
  p_limit integer default 25,
  p_offset integer default 0
)
returns table (
  id uuid,
  full_name text,
  email text,
  phone text,
  is_active boolean,
  created_at timestamptz,
  bookings_count integer,
  completed_count integer,
  total_spent numeric,
  last_booking_at timestamptz,
  total_count bigint
)
language sql
stable
set search_path = ''
as $$
  with q as (
    select '%' || replace(replace(replace(btrim(coalesce(p_q, '')), '\', '\\'), '%', '\%'), '_', '\_') || '%' as pattern,
           btrim(coalesce(p_q, '')) <> '' as has_q
  ),
  stats as (
    select b.customer_id,
           count(*)::integer as bookings_count,
           (count(*) filter (where b.status = 'completed'))::integer as completed_count,
           max(b.created_at) as last_booking_at
      from public.bookings b
     group by b.customer_id
  ),
  paid as (
    select p.customer_id, sum(p.amount) as amount
      from public.payments p
     where p.status = 'successful'
     group by p.customer_id
  ),
  refunded as (
    select b.customer_id, sum(r.amount) as amount
      from public.payment_refunds r
      join public.bookings b on b.id = r.booking_id
     group by b.customer_id
  ),
  rows as (
    select c.id, c.full_name, c.email, c.phone, c.is_active, c.created_at,
           coalesce(s.bookings_count, 0) as bookings_count,
           coalesce(s.completed_count, 0) as completed_count,
           coalesce(pd.amount, 0) - coalesce(rf.amount, 0) as total_spent,
           s.last_booking_at
      from public.profiles c
      left join stats s on s.customer_id = c.id
      left join paid pd on pd.customer_id = c.id
      left join refunded rf on rf.customer_id = c.id
     where c.role = 'customer'
       and (p_id is null or c.id = p_id)
       and (p_active is null or c.is_active = p_active)
       and (p_has_bookings is null or (coalesce(s.bookings_count, 0) > 0) = p_has_bookings)
       and (not (select has_q from q)
            or c.full_name ilike (select pattern from q)
            or c.email ilike (select pattern from q)
            or c.phone ilike (select pattern from q))
  )
  select r.id, r.full_name, r.email, r.phone, r.is_active, r.created_at,
         r.bookings_count, r.completed_count, r.total_spent, r.last_booking_at,
         count(*) over () as total_count
    from rows r
   order by
     case when p_sort = 'name' then lower(coalesce(r.full_name, '')) end asc,
     case when p_sort = 'bookings' then r.bookings_count end desc,
     case when p_sort = 'spent' then r.total_spent end desc,
     r.created_at desc, r.id
   limit greatest(p_limit, 0) offset greatest(p_offset, 0);
$$;

-- -----------------------------------------------------------------------------
-- 4. Reviews: a page of reviews, and the figures above the list.
-- -----------------------------------------------------------------------------
create or replace function public.admin_review_list(
  p_status text default null,
  p_rating integer default null,
  p_q text default null,
  p_limit integer default 25,
  p_offset integer default 0
)
returns table (
  id uuid,
  booking_id uuid,
  booking_number bigint,
  customer_id uuid,
  customer_name text,
  service_name text,
  package_name text,
  rating integer,
  comment text,
  status text,
  created_at timestamptz,
  moderated_at timestamptz,
  total_count bigint
)
language sql
stable
set search_path = ''
as $$
  with q as (
    select '%' || replace(replace(replace(btrim(coalesce(p_q, '')), '\', '\\'), '%', '\%'), '_', '\_') || '%' as pattern,
           btrim(coalesce(p_q, '')) <> '' as has_q
  )
  select rv.id, rv.booking_id, b.booking_number, rv.customer_id,
         coalesce(nullif(btrim(c.full_name), ''), b.customer_name) as customer_name,
         b.service_name, b.package_name, rv.rating::integer, rv.comment, rv.status,
         rv.created_at, rv.moderated_at,
         count(*) over () as total_count
    from public.reviews rv
    join public.bookings b on b.id = rv.booking_id
    left join public.profiles c on c.id = rv.customer_id
   where (p_status is null or rv.status = p_status)
     and (p_rating is null or rv.rating = p_rating)
     and (not (select has_q from q)
          or rv.comment ilike (select pattern from q)
          or b.service_name ilike (select pattern from q)
          or c.full_name ilike (select pattern from q)
          or b.customer_name ilike (select pattern from q))
   order by rv.created_at desc, rv.id
   limit greatest(p_limit, 0) offset greatest(p_offset, 0);
$$;

create or replace function public.admin_review_summary()
returns table (
  total integer,
  published integer,
  hidden integer,
  average_rating numeric,
  by_rating jsonb
)
language sql
stable
set search_path = ''
as $$
  select
    count(*)::integer,
    (count(*) filter (where status = 'published'))::integer,
    (count(*) filter (where status = 'hidden'))::integer,
    -- The average of what customers see: published reviews only.
    round(avg(rating) filter (where status = 'published'), 2),
    jsonb_build_object(
      '1', count(*) filter (where rating = 1),
      '2', count(*) filter (where rating = 2),
      '3', count(*) filter (where rating = 3),
      '4', count(*) filter (where rating = 4),
      '5', count(*) filter (where rating = 5)
    )
  from public.reviews;
$$;

-- -----------------------------------------------------------------------------
-- 5. Revenue analytics: money per day / week / month in the business time zone.
--    Only buckets that have payments or refunds are returned; the backend fills
--    the empty ones with zero.
-- -----------------------------------------------------------------------------
create or replace function public.admin_revenue_series(
  p_from date,
  p_to date,
  p_group text default 'day',
  p_tz text default 'Asia/Kolkata'
)
returns table (
  bucket date,
  collected numeric,
  refunded numeric,
  payments integer,
  refunds integer
)
language sql
stable
set search_path = ''
as $$
  with paid as (
    select (date_trunc(p_group, p.paid_at at time zone p_tz))::date as bucket,
           sum(p.amount) as amount,
           count(*)::integer as n
      from public.payments p
     where p.status = 'successful'
       and (p.paid_at at time zone p_tz)::date between p_from and p_to
     group by 1
  ),
  back as (
    select (date_trunc(p_group, r.created_at at time zone p_tz))::date as bucket,
           sum(r.amount) as amount,
           count(*)::integer as n
      from public.payment_refunds r
     where (r.created_at at time zone p_tz)::date between p_from and p_to
     group by 1
  )
  select coalesce(a.bucket, z.bucket) as bucket,
         coalesce(a.amount, 0) as collected,
         coalesce(z.amount, 0) as refunded,
         coalesce(a.n, 0) as payments,
         coalesce(z.n, 0) as refunds
    from paid a
    full outer join back z on z.bucket = a.bucket
   order by 1;
$$;

-- -----------------------------------------------------------------------------
-- 6. Refunds: every recorded refund with its payment and booking.
--    coverage = 'full' when the payment's refunds add up to its whole amount.
-- -----------------------------------------------------------------------------
create or replace function public.admin_refund_list(
  p_q text default null,
  p_from date default null,
  p_to date default null,
  p_tz text default 'Asia/Kolkata',
  p_limit integer default 25,
  p_offset integer default 0
)
returns table (
  id uuid,
  payment_id uuid,
  booking_id uuid,
  booking_number bigint,
  customer_id uuid,
  customer_name text,
  amount numeric,
  note text,
  recorded_by_name text,
  created_at timestamptz,
  payment_amount numeric,
  payment_status text,
  payment_method text,
  payment_reference text,
  refunded_on_payment numeric,
  coverage text,
  total_count bigint,
  total_amount numeric
)
language sql
stable
set search_path = ''
as $$
  with q as (
    select btrim(coalesce(p_q, '')) as raw,
           '%' || replace(replace(replace(btrim(coalesce(p_q, '')), '\', '\\'), '%', '\%'), '_', '\_') || '%' as pattern,
           btrim(coalesce(p_q, '')) <> '' as has_q,
           -- "FF-000123", "ff123" or "123" all find booking number 123.
           nullif(regexp_replace(btrim(coalesce(p_q, '')), '^[Ff][Ff]-?', ''), '') as digits
  ),
  totals as (
    select r.payment_id, sum(r.amount) as refunded
      from public.payment_refunds r
     group by r.payment_id
  )
  select r.id, r.payment_id, r.booking_id, b.booking_number, b.customer_id,
         coalesce(nullif(btrim(c.full_name), ''), b.customer_name) as customer_name,
         r.amount, r.note,
         nullif(btrim(a.full_name), '') as recorded_by_name,
         r.created_at,
         p.amount as payment_amount, p.status::text as payment_status, p.method as payment_method,
         p.provider_payment_id as payment_reference,
         t.refunded as refunded_on_payment,
         case when t.refunded >= p.amount then 'full' else 'partial' end as coverage,
         count(*) over () as total_count,
         sum(r.amount) over () as total_amount
    from public.payment_refunds r
    join public.payments p on p.id = r.payment_id
    join public.bookings b on b.id = r.booking_id
    join totals t on t.payment_id = r.payment_id
    left join public.profiles c on c.id = b.customer_id
    left join public.profiles a on a.id = r.recorded_by
   where (p_from is null or (r.created_at at time zone p_tz)::date >= p_from)
     and (p_to is null or (r.created_at at time zone p_tz)::date <= p_to)
     and (not (select has_q from q)
          or b.customer_name ilike (select pattern from q)
          or c.full_name ilike (select pattern from q)
          or p.provider_payment_id ilike (select pattern from q)
          or ((select digits from q) ~ '^[0-9]+$' and b.booking_number = (select digits from q)::bigint))
   order by r.created_at desc, r.id
   limit greatest(p_limit, 0) offset greatest(p_offset, 0);
$$;

-- -----------------------------------------------------------------------------
-- 7. Reports (rows for a date range; the backend turns them into a preview or CSV).
-- -----------------------------------------------------------------------------
-- Bookings scheduled in the range.
create or replace function public.admin_report_bookings(
  p_from date,
  p_to date,
  p_limit integer default 50
)
returns table (
  booking_number bigint,
  scheduled_date date,
  status text,
  customer_name text,
  customer_phone text,
  service_name text,
  package_name text,
  vehicle_type text,
  city text,
  pincode text,
  driver_name text,
  total_amount numeric,
  paid_amount numeric,
  refunded_amount numeric,
  created_at timestamptz,
  total_count bigint
)
language sql
stable
set search_path = ''
as $$
  select b.booking_number, b.scheduled_date, b.status::text, b.customer_name, b.customer_phone,
         b.service_name, b.package_name, b.vehicle_type::text, b.city, b.pincode,
         (select coalesce(nullif(btrim(d.full_name), ''), d.driver_login_id)
            from public.driver_assignments da
            join public.profiles d on d.id = da.driver_id
           where da.booking_id = b.id and da.is_active
           limit 1) as driver_name,
         b.total_amount,
         coalesce((select sum(p.amount) from public.payments p
                    where p.booking_id = b.id and p.status = 'successful'), 0) as paid_amount,
         coalesce((select sum(r.amount) from public.payment_refunds r
                    where r.booking_id = b.id), 0) as refunded_amount,
         b.created_at,
         count(*) over () as total_count
    from public.bookings b
   where b.scheduled_date between p_from and p_to
   order by b.scheduled_date, b.booking_number
   limit greatest(p_limit, 0);
$$;

-- Payments created in the range.
create or replace function public.admin_report_payments(
  p_from date,
  p_to date,
  p_tz text default 'Asia/Kolkata',
  p_limit integer default 50
)
returns table (
  created_at timestamptz,
  paid_at timestamptz,
  booking_number bigint,
  customer_name text,
  kind text,
  status text,
  amount numeric,
  method text,
  reference text,
  refunded_amount numeric,
  total_count bigint
)
language sql
stable
set search_path = ''
as $$
  select p.created_at, p.paid_at, b.booking_number, b.customer_name, p.kind, p.status::text,
         p.amount, p.method, p.provider_payment_id as reference,
         coalesce((select sum(r.amount) from public.payment_refunds r
                    where r.payment_id = p.id), 0) as refunded_amount,
         count(*) over () as total_count
    from public.payments p
    join public.bookings b on b.id = p.booking_id
   where (p.created_at at time zone p_tz)::date between p_from and p_to
   order by p.created_at, p.id
   limit greatest(p_limit, 0);
$$;

-- Each driver's jobs among bookings scheduled in the range.
create or replace function public.admin_report_drivers(
  p_from date,
  p_to date,
  p_limit integer default 50
)
returns table (
  driver_name text,
  login_id text,
  is_active boolean,
  jobs_assigned integer,
  jobs_completed integer,
  completed_value numeric,
  total_count bigint
)
language sql
stable
set search_path = ''
as $$
  select coalesce(nullif(btrim(d.full_name), ''), d.driver_login_id, 'Driver') as driver_name,
         d.driver_login_id as login_id,
         d.is_active,
         count(distinct b.id)::integer as jobs_assigned,
         (count(distinct b.id) filter (where da.is_active and b.status = 'completed'))::integer
           as jobs_completed,
         coalesce(sum(b.total_amount) filter (
           where da.is_active and b.status = 'completed'), 0) as completed_value,
         count(*) over () as total_count
    from public.profiles d
    left join public.driver_assignments da on da.driver_id = d.id
    left join public.bookings b on b.id = da.booking_id
         and b.scheduled_date between p_from and p_to
   where d.role = 'driver'
   group by d.id
   order by 1, d.id
   limit greatest(p_limit, 0);
$$;

-- -----------------------------------------------------------------------------
-- Grants: only the backend (service role) may call the report functions.
-- -----------------------------------------------------------------------------
revoke all on function public.admin_customer_list(text, boolean, boolean, text, uuid, integer, integer)
  from public, anon, authenticated;
revoke all on function public.admin_review_list(text, integer, text, integer, integer)
  from public, anon, authenticated;
revoke all on function public.admin_review_summary() from public, anon, authenticated;
revoke all on function public.admin_revenue_series(date, date, text, text)
  from public, anon, authenticated;
revoke all on function public.admin_refund_list(text, date, date, text, integer, integer)
  from public, anon, authenticated;
revoke all on function public.admin_report_bookings(date, date, integer)
  from public, anon, authenticated;
revoke all on function public.admin_report_payments(date, date, text, integer)
  from public, anon, authenticated;
revoke all on function public.admin_report_drivers(date, date, integer)
  from public, anon, authenticated;

grant execute on function public.admin_customer_list(text, boolean, boolean, text, uuid, integer, integer)
  to service_role;
grant execute on function public.admin_review_list(text, integer, text, integer, integer)
  to service_role;
grant execute on function public.admin_review_summary() to service_role;
grant execute on function public.admin_revenue_series(date, date, text, text) to service_role;
grant execute on function public.admin_refund_list(text, date, date, text, integer, integer)
  to service_role;
grant execute on function public.admin_report_bookings(date, date, integer) to service_role;
grant execute on function public.admin_report_payments(date, date, text, integer) to service_role;
grant execute on function public.admin_report_drivers(date, date, integer) to service_role;
