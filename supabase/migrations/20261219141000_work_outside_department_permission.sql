-- Migration: "Work Outside Department" permission
--
-- Lets staff assigned to departments choose "No Department" in the
-- department switcher and work on records outside every department.
-- The role editor lists it only when Manage Departments is on.
--
-- Added to role 'Owner' only (public.permissions.access, which is the list
-- the role editor offers, and public.users.access for Owner users). Owners
-- already have 'View All Departments', so this changes nothing for them.
-- No other role or user gets it. Appends only what is missing, so running
-- it again changes nothing. Works whether access is text[] or jsonb.
--
-- Preview (read-only):
--   select 'permissions' as source, p.role, null::text as user_id,
--          null::text as user_name
--     from public.permissions p
--    where p.role = 'Owner'
--      and not (coalesce(to_jsonb(p.access), '[]'::jsonb) ? 'Work Outside Department')
--   union all
--   select 'users', u.role, u.user_id::text, u.name
--     from public.users u
--    where u.role = 'Owner'
--      and not (coalesce(to_jsonb(u.access), '[]'::jsonb) ? 'Work Outside Department');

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
            set access = array_append(coalesce(access, ''{}''::text[]), ''Work Outside Department'')
          where role = ''Owner''
            and not (coalesce(access, ''{}''::text[]) @> array[''Work Outside Department'']::text[])',
        tbl);
    elsif col_type = 'jsonb' then
      execute format(
        'update public.%I
            set access = coalesce(access, ''[]''::jsonb) || to_jsonb(''Work Outside Department''::text)
          where role = ''Owner''
            and not (coalesce(access, ''[]''::jsonb) ? ''Work Outside Department'')',
        tbl);
    else
      raise notice 'public.%.access not found or of type %; skipped', tbl, col_type;
    end if;
  end loop;
end $$;
