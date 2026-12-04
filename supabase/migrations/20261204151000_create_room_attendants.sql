-- Migration: Create room_attendants table for Hotel Management
-- Matches RoomAttendantClass in lib/classes/temp_room_attendants/room_attendant_class.dart

create table if not exists public.room_attendants (
  uuid text primary key,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  shop_id bigint not null,
  name text not null,
  phone text,
  email text,
  department_uuid text,
  department_name text
);

create index if not exists idx_room_attendants_shop_id
  on public.room_attendants (shop_id);

create index if not exists idx_room_attendants_shop_name
  on public.room_attendants (shop_id, name);

alter table public.room_attendants enable row level security;

do $$
begin
  if not exists (
    select 1
    from pg_policies
    where schemaname = 'public'
      and tablename = 'room_attendants'
      and policyname = 'room_attendants_authenticated_all'
  ) then
    create policy room_attendants_authenticated_all
      on public.room_attendants
      for all
      to authenticated
      using (true)
      with check (true);
  end if;
end
$$;
