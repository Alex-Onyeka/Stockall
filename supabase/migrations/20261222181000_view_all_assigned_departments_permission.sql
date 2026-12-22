-- Migration: Rename "Work Outside Department" -> "View All Assigned Departments"
--
-- Lets staff assigned to specific departments choose "All My Departments" in the
-- department switcher to view records from all of their assigned departments plus
-- records not in any department (while hiding other unassigned departments).
--
-- 1. Replaces any existing 'Work Outside Department' (or 'View Assigned Departments')
--    entries with 'View All Assigned Departments' across public.permissions and
--    public.users (deduplicated).
-- 2. Ensures role 'Owner' has 'View All Assigned Departments' in both tables so
--    the Customize Role editor lists it when Manage Departments is on.
-- Safe to run multiple times; supports both text[] (ARRAY) and jsonb access columns.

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
      -- Replace legacy permission names with 'View All Assigned Departments' (deduplicated)
      execute format(
        'update public.%I
            set access = (
              select array_agg(distinct val)
                from unnest(
                  array_replace(
                    array_replace(coalesce(access, ''{}''::text[]), ''Work Outside Department'', ''View All Assigned Departments''),
                    ''View Assigned Departments'',
                    ''View All Assigned Departments''
                  )
                ) as val
            )
          where coalesce(access, ''{}''::text[]) && array[''Work Outside Department'', ''View Assigned Departments'']::text[]',
        tbl);

      -- Ensure role 'Owner' includes 'View All Assigned Departments'
      execute format(
        'update public.%I
            set access = array_append(coalesce(access, ''{}''::text[]), ''View All Assigned Departments'')
          where role = ''Owner''
            and not (coalesce(access, ''{}''::text[]) @> array[''View All Assigned Departments'']::text[])',
        tbl);
    elsif col_type = 'jsonb' then
      -- Replace legacy permission names with 'View All Assigned Departments' (deduplicated)
      execute format(
        'update public.%I
            set access = (
              select coalesce(jsonb_agg(distinct to_jsonb(
                case
                  when elem in (''Work Outside Department'', ''View Assigned Departments'')
                    then ''View All Assigned Departments''
                  else elem
                end
              )), ''[]''::jsonb)
                from jsonb_array_elements_text(coalesce(access, ''[]''::jsonb)) as elem
            )
          where coalesce(access, ''[]''::jsonb) ?| array[''Work Outside Department'', ''View Assigned Departments'']',
        tbl);

      -- Ensure role 'Owner' includes 'View All Assigned Departments'
      execute format(
        'update public.%I
            set access = coalesce(access, ''[]''::jsonb) || to_jsonb(''View All Assigned Departments''::text)
          where role = ''Owner''
            and not (coalesce(access, ''[]''::jsonb) ? ''View All Assigned Departments'')',
        tbl);
    else
      raise notice 'public.%.access not found or of type %; skipped', tbl, col_type;
    end if;
  end loop;
end $$;
