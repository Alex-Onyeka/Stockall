-- 20261215150000_booking_overstay.sql
alter table public.booking_records
  add column if not exists checked_out_at timestamptz,
  add column if not exists overstay_minutes integer,
  add column if not exists overstay_amount numeric;
