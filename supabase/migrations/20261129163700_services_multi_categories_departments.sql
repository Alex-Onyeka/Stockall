-- Add multi-category and multi-department support to public.services
-- Safe, idempotent migration preserving all existing columns and records.

begin;

alter table if exists public.services
  add column if not exists categories jsonb not null default '[]'::jsonb,
  add column if not exists department_uuids jsonb not null default '[]'::jsonb;

-- Backfill department_uuids from legacy single department_id (uuid) where empty
update public.services
set department_uuids = jsonb_build_array(department_id::text)
where department_id is not null
  and length(trim(department_id::text)) > 0
  and department_uuids = '[]'::jsonb;

create index if not exists idx_services_categories_gin
  on public.services using gin (categories);

create index if not exists idx_services_department_uuids_gin
  on public.services using gin (department_uuids);

commit;
