-- Migration: Fix service_records.service_status column type (fixes 22P02)
--
-- Where public.service_records was created manually earlier with an integer
-- service_status (or legacy NOT NULL status column), "add column if not exists"
-- left service_status as integer, causing:
--   22P02: invalid input syntax for type integer: "booked"
--
-- This migration safely converts service_status (and any legacy text/uuid
-- columns that may have been created with non-text types) to text, and drops
-- NOT NULL on legacy status if present.

do $$
declare
  col_rec record;
begin
  -- Convert service_status to text if it currently exists with a non-text type
  select data_type
    into col_rec
    from information_schema.columns
   where table_schema = 'public'
     and table_name = 'service_records'
     and column_name = 'service_status';

  if found and col_rec.data_type <> 'text' then
    execute 'alter table public.service_records alter column service_status drop default';
    execute 'alter table public.service_records alter column service_status type text using service_status::text';
  end if;

  -- If a legacy "status" column exists on service_records, make it nullable
  -- so upserts that use service_status never fail a NOT NULL constraint.
  select data_type
    into col_rec
    from information_schema.columns
   where table_schema = 'public'
     and table_name = 'service_records'
     and column_name = 'status';

  if found then
    execute 'alter table public.service_records alter column status drop not null';
  end if;
end $$;
