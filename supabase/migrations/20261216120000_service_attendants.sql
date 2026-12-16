-- Migration: Service attendants.
--
-- The people who carry out services, the attendant columns on services,
-- bookings and receipts, and a service's duration and buffer.
--
-- Run this BEFORE the app version that uses it ships: that version sends
-- these columns, so saving services, bookings and receipts would fail to
-- sync without them. Running it again changes nothing.

create table if not exists public.service_attendants (
  uuid text primary key,
  shop_id bigint not null,
  name text not null,
  phone text,
  department_uuid text,
  department_name text,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz
);

create index if not exists idx_service_attendants_shop
  on public.service_attendants (shop_id, name);

-- Same policy as room_service_records: any signed-in user.
alter table public.service_attendants enable row level security;
do $$
begin
  if not exists (
    select 1 from pg_policies
     where schemaname = 'public'
       and tablename = 'service_attendants'
       and policyname = 'service_attendants_authenticated_all'
  ) then
    create policy service_attendants_authenticated_all
      on public.service_attendants
      for all to authenticated using (true) with check (true);
  end if;
end $$;

-- Who can do the service, how long it takes, and the time kept free after
-- each booking. (The old duration columns were dropped in
-- 20261130075000_align_services_table_to_model.sql.)
alter table public.services
  add column if not exists attendant_uuids jsonb not null default '[]'::jsonb,
  add column if not exists duration_minutes integer,
  add column if not exists buffer_minutes integer;

-- Who does the booking: an attendant, or ("Myself") a signed-in user.
alter table public.service_records
  add column if not exists attendant_uuid text,
  add column if not exists attendant_user_id text,
  add column if not exists attendant_name text,
  add column if not exists started_at timestamptz,
  add column if not exists no_show_at timestamptz,
  add column if not exists buffer_minutes integer;

create index if not exists idx_service_records_shop_attendant
  on public.service_records (shop_id, attendant_uuid, record_start)
  where attendant_uuid is not null;

alter table public.receipts
  add column if not exists service_record_attendant_name text;
