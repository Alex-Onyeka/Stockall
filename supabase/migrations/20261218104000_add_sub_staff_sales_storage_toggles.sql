-- Add sales/storage feature toggles and multi-department support to sub_staff
-- so each sub-staff can be independently enabled for Cart/Sales and/or Storage
-- item history operations, and assigned to one or more departments.

alter table public.sub_staff
  add column if not exists turn_on_sales boolean not null default true,
  add column if not exists turn_on_storage boolean not null default false,
  add column if not exists department_uuids text[] not null default '{}';

-- Backfill any legacy rows that might have NULL values (safe & idempotent).
update public.sub_staff
set turn_on_sales = true
where turn_on_sales is null;

update public.sub_staff
set turn_on_storage = false
where turn_on_storage is null;

update public.sub_staff
set department_uuids = array[department_uuid::text]
where department_uuid is not null
  and coalesce(array_length(department_uuids, 1), 0) = 0;
