-- When the guest was checked in. Null: not checked in yet (reserved),
-- or cancelled / no-show before check-in.
alter table public.booking_records
  add column if not exists checked_in_at timestamptz;

-- Bookings already checked in (active 0, checked out 2). They were
-- checked in when created, or (reservations) at or after their start.
-- The exact time stayed on the device that did it.
-- Best estimate: the later of created and start.
-- hotel_set_updated_at is off for this update only, so updated_at is
-- kept. Otherwise a device's offline edit to one of these bookings
-- would be skipped at upload as "remote is newer".
alter table public.booking_records disable trigger hotel_set_updated_at;

update public.booking_records
   set checked_in_at = greatest(created_at, booking_start)
 where checked_in_at is null
   and status in (0, 2);

alter table public.booking_records enable trigger hotel_set_updated_at;
