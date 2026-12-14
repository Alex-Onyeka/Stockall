-- 20261215120000_room_housekeeping.sql
-- Null = not set on the server yet; the app then keeps the device's status.
alter table public.rooms
  add column if not exists housekeeping_status integer,
  add column if not exists housekeeping_updated_at timestamptz,
  add column if not exists housekeeping_ready_at timestamptz;
