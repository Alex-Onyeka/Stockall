-- Migration: Services on sales.
--
-- public.services and public.service_records were created by hand on the
-- live project. No migration in this repo creates them; the four earlier
-- services migrations only alter public.services.

-- Shop switch for Services. Already exists on the live project (made by hand);
-- this makes it explicit. No-op where the column exists.
alter table public.shops
  add column if not exists manage_services boolean default false;
