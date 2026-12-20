-- Add separate default early check-in and late check-out billing modes & custom
-- amounts to shops, corresponding fields to booking_records, and grant
-- "Manage Early Booking Extra Hours Cost" to Owner and General Manager.

alter table public.shops
  add column if not exists default_early_check_in_billing_mode integer not null default 0,
  add column if not exists default_early_check_in_custom_amount double precision,
  add column if not exists default_late_check_out_billing_mode integer not null default 0,
  add column if not exists default_late_check_out_custom_amount double precision;

alter table public.booking_records
  add column if not exists extra_hours_custom_amount double precision,
  add column if not exists late_check_out_billing_mode integer,
  add column if not exists late_check_out_custom_amount double precision;

-- Grant "Manage Early Booking Extra Hours Cost" to Owner and General Manager
-- across both public.permissions (role templates) and public.users (existing staff).
-- Idempotent: works whether access is text[] or jsonb, and safe to re-run.
do $$
declare
  tbl text;
  col_type text;
begin
  foreach tbl in array array['permissions', 'users'] loop
    select data_type into col_type
      from information_schema.columns
     where table_schema = 'public'
       and table_name = tbl
       and column_name = 'access';

    if col_type = 'ARRAY' then
      execute format(
        'update public.%I
            set access = array_append(coalesce(access, ''{}''::text[]), ''Manage Early Booking Extra Hours Cost'')
          where role in (''Owner'', ''General Manager'')
            and not (coalesce(access, ''{}''::text[]) @> array[''Manage Early Booking Extra Hours Cost'']::text[])',
        tbl);
    elsif col_type = 'jsonb' then
      execute format(
        'update public.%I
            set access = coalesce(access, ''[]''::jsonb) || to_jsonb(''Manage Early Booking Extra Hours Cost''::text)
          where role in (''Owner'', ''General Manager'')
            and not (coalesce(access, ''[]''::jsonb) ? ''Manage Early Booking Extra Hours Cost'')',
        tbl);
    else
      raise notice 'public.%.access not found or of type %; skipped', tbl, col_type;
    end if;
  end loop;
end $$;
