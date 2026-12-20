-- Rooms > Manage Room Settings > Manage Bookings Under Department.
-- Null = on (bookings follow department visibility, today's behaviour).
alter table public.shops
  add column if not exists manage_bookings_under_department boolean;
