-- How booking_records.discount is read: null or 0 = a percentage,
-- 1 = a fixed amount taken off the total.
alter table public.booking_records
  add column if not exists discount_type smallint;
