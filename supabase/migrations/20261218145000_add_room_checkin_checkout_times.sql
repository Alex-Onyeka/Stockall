-- Add per-room Check-In and Check-Out time overrides (HH:mm).
-- Null means fall back to the shop's General Room Settings times.

alter table public.rooms
  add column if not exists booking_start_time text,
  add column if not exists booking_end_time text;
