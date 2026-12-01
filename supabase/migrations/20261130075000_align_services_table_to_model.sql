-- Align public.services table with current ServiceModel structure
-- Drops removed legacy/unused columns while preserving existing data in categories & department_uuids.

begin;

-- Backfill department_uuids from department_id before dropping department_id
update public.services
set department_uuids = jsonb_build_array(department_id::text)
where department_id is not null
  and department_uuids = '[]'::jsonb;

-- Drop foreign key constraint and indexes tied to removed columns
alter table if exists public.services
  drop constraint if exists services_department_id_fkey1;

drop index if exists public.idx_services_department_id;
drop index if exists public.idx_services_category;

-- Drop removed columns
alter table if exists public.services
  drop column if exists department_id,
  drop column if exists department_name,
  drop column if exists category,
  drop column if exists duration,
  drop column if exists duration_unit,
  drop column if exists allow_overlapping,
  drop column if exists location_type,
  drop column if exists location,
  drop column if exists address,
  drop column if exists is_taxable;

commit;
