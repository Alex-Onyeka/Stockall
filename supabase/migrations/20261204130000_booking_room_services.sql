-- Room service records on a booking (BookingRecord.roomServices): time,
-- note and the sub-staff who did it, stored as jsonb like a room's
-- unavailable_periods. The app only sends the key once room service was
-- recorded on a booking.
alter table public.booking_records
  add column if not exists room_services jsonb not null default '[]'::jsonb;
