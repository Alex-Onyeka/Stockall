-- Migration: Add billing_mode to public.booking_records for full-time
-- early check-in / extra hours billing options:
--   NULL / 0 = Charge Extra Day (round partial day up)
--   1        = Waive Extra Hours (charge whole days only, min 1 day)
--   2        = Add Extra Hours (whole days + extra hours)

ALTER TABLE public.booking_records
  ADD COLUMN IF NOT EXISTS billing_mode integer;
