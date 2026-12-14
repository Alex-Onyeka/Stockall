-- Migration: "View All Bookings" permission
--
-- Grants "View All Bookings" to Owner, General Manager, and any role/user
-- that already has "View All Departments", allowing them to see all bookings
-- across every department. Staff without "View All Bookings" see bookings
-- filtered only by department (their department + unassigned), never by creator.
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
      execute format(
        'update public.%I
            set access = array_append(coalesce(access, ''{}''::text[]), ''View All Bookings'')
          where (role in (''Owner'', ''General Manager'')
                 or coalesce(access, ''{}''::text[]) @> array[''View All Departments'']::text[])
            and not (coalesce(access, ''{}''::text[]) @> array[''View All Bookings'']::text[])',
        tbl);
    elsif col_type = 'jsonb' then
      execute format(
        'update public.%I
            set access = coalesce(access, ''[]''::jsonb) || to_jsonb(''View All Bookings''::text)
          where (role in (''Owner'', ''General Manager'')
                 or coalesce(access, ''[]''::jsonb) ? ''View All Departments'')
            and not (coalesce(access, ''[]''::jsonb) ? ''View All Bookings'')',
        tbl);
    else
      raise notice 'public.%.access not found or of type %; skipped', tbl, col_type;
    end if;
  end loop;
end $$;
