-- Migration: Service Records (Hotel-style management for Services)
--
-- Supports:
--   1. Booking / recording a service directly from Service Details or Cart
--      with optional start date/time (defaults to now), optional end date/time,
--      manual ending before end time or when open-ended, no-overlap scheduling,
--      and customizable per-service statuses.
--   2. Adding items to a service record as Pay Now (receipt) or Add to Record
--      (invoice) via service_record_uuid on receipts, invoices, and orders.
--   3. Recording service record payments (sales_type_index = 6) and refunds
--      (sales_type_index = 7) on receipts, mirroring hotel booking receipts.
--   4. Optional unavailable_reason on public.services.
--
-- Idempotent: safe to run whether public.service_records already exists
-- (created manually earlier) or is being created fresh.

-- 1. public.services: optional reason when toggled unavailable
alter table public.services
  add column if not exists unavailable_reason text;

-- 2. public.service_records: create if missing, then ensure all columns exist
create table if not exists public.service_records (
  uuid text primary key,
  shop_id bigint not null,
  service_uuid text not null,
  service_name text not null,
  customer_uuid text,
  customer_name text,
  record_start timestamptz not null default now(),
  record_end timestamptz,
  ended_at timestamptz,
  quantity double precision not null default 1,
  unit_name text,
  rate_price_uuid text,
  rate_name text,
  unit_price double precision not null default 0,
  is_custom_price boolean not null default false,
  subtotal double precision not null default 0,
  discount double precision default 0,
  discount_type integer default 0,
  amount double precision not null default 0,
  amount_paid double precision default 0,
  service_status text,
  cancelled_at timestamptz,
  cancel_reason text,
  comment text,
  staff_id text,
  staff_name text,
  sub_staff_uuid text,
  sub_staff_name text,
  department_uuid text,
  department_name text,
  session_uuid text,
  created_at timestamptz not null default now(),
  updated_at timestamptz
);

-- Ensure every column exists when public.service_records already existed
alter table public.service_records
  add column if not exists shop_id bigint,
  add column if not exists service_uuid text,
  add column if not exists service_name text,
  add column if not exists customer_uuid text,
  add column if not exists customer_name text,
  add column if not exists record_start timestamptz default now(),
  add column if not exists record_end timestamptz,
  add column if not exists ended_at timestamptz,
  add column if not exists quantity double precision default 1,
  add column if not exists unit_name text,
  add column if not exists rate_price_uuid text,
  add column if not exists rate_name text,
  add column if not exists unit_price double precision default 0,
  add column if not exists is_custom_price boolean default false,
  add column if not exists subtotal double precision default 0,
  add column if not exists discount double precision default 0,
  add column if not exists discount_type integer default 0,
  add column if not exists amount double precision default 0,
  add column if not exists amount_paid double precision default 0,
  add column if not exists service_status text,
  add column if not exists cancelled_at timestamptz,
  add column if not exists cancel_reason text,
  add column if not exists comment text,
  add column if not exists staff_id text,
  add column if not exists staff_name text,
  add column if not exists sub_staff_uuid text,
  add column if not exists sub_staff_name text,
  add column if not exists department_uuid text,
  add column if not exists department_name text,
  add column if not exists session_uuid text,
  add column if not exists created_at timestamptz default now(),
  add column if not exists updated_at timestamptz;

create index if not exists idx_service_records_shop_start
  on public.service_records (shop_id, record_start desc);

create index if not exists idx_service_records_shop_service
  on public.service_records (shop_id, service_uuid);

create index if not exists idx_service_records_shop_customer
  on public.service_records (shop_id, customer_uuid)
  where customer_uuid is not null;

-- 3. Link receipts, invoices, and orders to service_records (mirrors booking_uuid)
alter table public.receipts
  add column if not exists service_record_uuid text,
  add column if not exists service_record_service_uuid text,
  add column if not exists service_record_service_name text,
  add column if not exists service_record_start timestamptz,
  add column if not exists service_record_end timestamptz;

create index if not exists idx_receipts_service_record_uuid
  on public.receipts (shop_id, service_record_uuid)
  where service_record_uuid is not null;

alter table public.invoices
  add column if not exists service_record_uuid text;

create index if not exists idx_invoices_service_record_uuid
  on public.invoices (shop_id, service_record_uuid)
  where service_record_uuid is not null;

alter table public.orders
  add column if not exists service_record_uuid text;

create index if not exists idx_orders_service_record_uuid
  on public.orders (shop_id, service_record_uuid)
  where service_record_uuid is not null;
