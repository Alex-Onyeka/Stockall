-- Add optional customer_additional_info column for temporary customer extra details
-- on both room bookings and service records.
ALTER TABLE public.booking_records
  ADD COLUMN IF NOT EXISTS customer_additional_info text;

ALTER TABLE public.service_records
  ADD COLUMN IF NOT EXISTS customer_additional_info text;
