-- Migration: Rooms visibility & "View All Rooms" permission
--
-- 1. Grants "View All Rooms" to Owner, General Manager, and any role/user
--    that already has "View All Departments", allowing them to see all rooms
--    across every department.
-- 2. Grants "View Rooms" to staff roles/users that have standard item/sales/
--    booking access so department staff can see rooms in their department and
--    rooms not assigned to any department (matching item visibility rules).
--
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
      -- 1. Grant "View All Rooms" to Owner, General Manager, or users with View All Departments
      execute format(
        'update public.%I
            set access = array_append(coalesce(access, ''{}''::text[]), ''View All Rooms'')
          where (role in (''Owner'', ''General Manager'')
                 or coalesce(access, ''{}''::text[]) @> array[''View All Departments'']::text[])
            and not (coalesce(access, ''{}''::text[]) @> array[''View All Rooms'']::text[])',
        tbl);

      -- 2. Grant "View Rooms" to staff who already have Make Sale, View Bookings, or View Items
      execute format(
        'update public.%I
            set access = array_append(coalesce(access, ''{}''::text[]), ''View Rooms'')
          where (role in (''Owner'', ''General Manager'')
                 or coalesce(access, ''{}''::text[]) && array[''Make Sale'', ''View Bookings'', ''View Items'', ''View All Rooms'']::text[])
            and not (coalesce(access, ''{}''::text[]) @> array[''View Rooms'']::text[])',
        tbl);

    elsif col_type = 'jsonb' then
      -- 1. Grant "View All Rooms" to Owner, General Manager, or users with View All Departments
      execute format(
        'update public.%I
            set access = coalesce(access, ''[]''::jsonb) || to_jsonb(''View All Rooms''::text)
          where (role in (''Owner'', ''General Manager'')
                 or coalesce(access, ''[]''::jsonb) ? ''View All Departments'')
            and not (coalesce(access, ''[]''::jsonb) ? ''View All Rooms'')',
        tbl);

      -- 2. Grant "View Rooms" to staff who already have Make Sale, View Bookings, or View Items
      execute format(
        'update public.%I
            set access = coalesce(access, ''[]''::jsonb) || to_jsonb(''View Rooms''::text)
          where (role in (''Owner'', ''General Manager'')
                 or coalesce(access, ''[]''::jsonb) ?| array[''Make Sale'', ''View Bookings'', ''View Items'', ''View All Rooms''])
            and not (coalesce(access, ''[]''::jsonb) ? ''View Rooms'')',
        tbl);
    else
      raise notice 'public.%.access not found or of type %; skipped', tbl, col_type;
    end if;
  end loop;
end $$;
