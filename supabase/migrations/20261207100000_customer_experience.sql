-- =============================================================================
-- Customer app upgrade: home banners, saved addresses, FAQs, maintenance
-- reminders, and two more fields on saved vehicles.
--
-- Everything here is read and written by the backend only (service role); the
-- app never touches these tables directly, and ownership is checked in the API.
-- Nothing is seeded: an empty table means the app shows nothing for it.
--
-- Not in this migration, on purpose: reward points, referrals and reviews. They
-- need business decisions first (points per rupee, referral reward, who may
-- review); see the proposal in the project notes.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Saved vehicles: manufacturing year and a default vehicle
-- -----------------------------------------------------------------------------
alter table public.customer_vehicles
  add column manufacturing_year smallint,
  add column is_default boolean not null default false;

alter table public.customer_vehicles
  add constraint customer_vehicles_year_valid
    check (manufacturing_year is null or manufacturing_year between 1980 and 2100);

-- At most one default vehicle per customer.
create unique index customer_vehicles_one_default_key
  on public.customer_vehicles (customer_id)
  where is_default;

-- -----------------------------------------------------------------------------
-- 2. Home banners (managed by an admin)
-- -----------------------------------------------------------------------------
create table public.home_banners (
  id uuid primary key default gen_random_uuid(),
  title text not null check (btrim(title) <> '' and char_length(title) <= 80),
  subtitle text check (subtitle is null or char_length(subtitle) <= 160),
  image_url text check (image_url is null or char_length(image_url) <= 500),
  cta_label text check (cta_label is null or char_length(cta_label) <= 30),
  -- Where the button leads: an in-app section, or one service.
  destination text not null default 'services'
    check (destination in ('services', 'bookings', 'garage', 'offers', 'support', 'service')),
  service_id uuid references public.services (id) on delete set null,
  display_order integer not null default 0,
  is_active boolean not null default true,
  starts_at timestamptz,
  ends_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint home_banners_window_order
    check (starts_at is null or ends_at is null or ends_at > starts_at),
  constraint home_banners_service_destination
    check (destination <> 'service' or service_id is not null)
);

create index home_banners_active_idx on public.home_banners (is_active, display_order);

create trigger home_banners_set_updated_at
  before update on public.home_banners
  for each row execute function public.set_updated_at();

-- -----------------------------------------------------------------------------
-- 3. Saved addresses
-- -----------------------------------------------------------------------------
create table public.customer_addresses (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null references public.profiles (id) on delete cascade,
  label text not null check (btrim(label) <> '' and char_length(label) <= 30),
  address_line text not null check (btrim(address_line) <> '' and char_length(address_line) <= 200),
  landmark text check (landmark is null or char_length(landmark) <= 100),
  city text not null check (btrim(city) <> '' and char_length(city) <= 60),
  state text check (state is null or char_length(state) <= 60),
  pincode text not null check (pincode ~ '^[1-9][0-9]{5}$'),
  latitude numeric(9, 6) check (latitude is null or latitude between -90 and 90),
  longitude numeric(9, 6) check (longitude is null or longitude between -180 and 180),
  is_default boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint customer_addresses_coordinates_pair
    check ((latitude is null) = (longitude is null))
);

create index customer_addresses_customer_idx
  on public.customer_addresses (customer_id, created_at);
create unique index customer_addresses_one_default_key
  on public.customer_addresses (customer_id)
  where is_default;

create trigger customer_addresses_set_updated_at
  before update on public.customer_addresses
  for each row execute function public.set_updated_at();

-- -----------------------------------------------------------------------------
-- 4. FAQs (managed by an admin)
-- -----------------------------------------------------------------------------
create table public.faqs (
  id uuid primary key default gen_random_uuid(),
  question text not null check (btrim(question) <> '' and char_length(question) <= 200),
  answer text not null check (btrim(answer) <> '' and char_length(answer) <= 1500),
  display_order integer not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index faqs_active_idx on public.faqs (is_active, display_order);

create trigger faqs_set_updated_at
  before update on public.faqs
  for each row execute function public.set_updated_at();

-- -----------------------------------------------------------------------------
-- 5. Maintenance reminders
--
-- A reminder is a date the customer chose (or accepted) for one of their own
-- vehicles. Nothing creates reminders automatically: there is no schedule data
-- to base one on. `notify` records whether the customer wants an in-app
-- notification when it is due.
-- -----------------------------------------------------------------------------
create table public.maintenance_reminders (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null references public.profiles (id) on delete cascade,
  vehicle_id uuid not null references public.customer_vehicles (id) on delete cascade,
  task text not null
    check (task in ('general_service', 'oil_change', 'brake_check', 'battery_check',
                    'chain_maintenance', 'other')),
  title text not null check (btrim(title) <> '' and char_length(title) <= 80),
  notes text check (notes is null or char_length(notes) <= 300),
  due_date date not null,
  notify boolean not null default true,
  completed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index maintenance_reminders_customer_idx
  on public.maintenance_reminders (customer_id, completed_at, due_date);
create index maintenance_reminders_vehicle_idx
  on public.maintenance_reminders (vehicle_id);

create trigger maintenance_reminders_set_updated_at
  before update on public.maintenance_reminders
  for each row execute function public.set_updated_at();

-- -----------------------------------------------------------------------------
-- Access: backend only. RLS on with no policies and no grants for the public
-- roles, exactly like customer_vehicles.
-- -----------------------------------------------------------------------------
alter table public.home_banners enable row level security;
alter table public.customer_addresses enable row level security;
alter table public.faqs enable row level security;
alter table public.maintenance_reminders enable row level security;

revoke all on table public.home_banners from anon, authenticated;
revoke all on table public.customer_addresses from anon, authenticated;
revoke all on table public.faqs from anon, authenticated;
revoke all on table public.maintenance_reminders from anon, authenticated;

grant all on table public.home_banners to service_role;
grant all on table public.customer_addresses to service_role;
grant all on table public.faqs to service_role;
grant all on table public.maintenance_reminders to service_role;
