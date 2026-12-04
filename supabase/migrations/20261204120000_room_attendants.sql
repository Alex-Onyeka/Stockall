-- Room attendants: sub-staff uuids (sub_staff.uuid) who look after a
-- room (RoomClass.attendantUuids). The app only sends the key once
-- attendants were set on a room.
alter table public.rooms
  add column if not exists attendant_uuids jsonb not null default '[]'::jsonb;
