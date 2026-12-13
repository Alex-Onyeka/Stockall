-- Appointment dates on orders, invoices and receipts, worked out by the app
-- from the service lines, so upcoming appointments can be found by date.
alter table public.orders
  add column if not exists appointment_from timestamptz,
  add column if not exists appointment_to   timestamptz;
alter table public.invoices
  add column if not exists appointment_from timestamptz,
  add column if not exists appointment_to   timestamptz;
alter table public.receipts
  add column if not exists appointment_from timestamptz,
  add column if not exists appointment_to   timestamptz;

create index if not exists idx_orders_shop_appointment
  on public.orders (shop_id, appointment_from) where appointment_from is not null;
create index if not exists idx_invoices_shop_appointment
  on public.invoices (shop_id, appointment_from) where appointment_from is not null;
create index if not exists idx_receipts_shop_appointment
  on public.receipts (shop_id, appointment_from) where appointment_from is not null;
