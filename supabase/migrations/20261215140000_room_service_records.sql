-- 20261215140000_room_service_records.sql
create table if not exists public.room_service_records (
  uuid text primary key,
  shop_id bigint not null,
  room_uuid text not null,
  room_name text,
  service_time timestamptz not null,
  note text,
  sub_staff_uuid text,
  sub_staff_name text,
  staff_id text,
  staff_name text,
  department_uuid text,
  department_name text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_room_service_records_shop_room
  on public.room_service_records (shop_id, room_uuid, service_time desc);

alter table public.room_service_records enable row level security;

do $$
begin
  if not exists (
    select 1 from pg_policies
    where schemaname = 'public' and tablename = 'room_service_records'
      and policyname = 'room_service_records_authenticated_all'
  ) then
    create policy room_service_records_authenticated_all
      on public.room_service_records
      for all to authenticated using (true) with check (true);
  end if;
end $$;
