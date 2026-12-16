-- Migration: Service attendant permissions.
--
-- Gives each role (public.permissions.access) and user (public.users.access)
-- a Service Attendants permission wherever it already has the matching
-- Services permission:
--   'Add Services'    -> 'View Service Attendants', 'Create Service Attendants'
--   'Update Services' -> 'View Service Attendants', 'Update Service Attendants'
--   'Delete Services' -> 'Delete Service Attendants'
-- and gives role 'Owner' all four. It only appends what is missing, so
-- running it again changes nothing. It works whether access is text[] or jsonb.
--
-- Preview (read-only): run this first to see which roles and users would get
-- which new permission. It works for text[] and jsonb access columns.
--
--   with pairs(has_perm, new_perm) as (values
--     ('Add Services',    'View Service Attendants'),
--     ('Update Services', 'View Service Attendants'),
--     ('Add Services',    'Create Service Attendants'),
--     ('Update Services', 'Update Service Attendants'),
--     ('Delete Services', 'Delete Service Attendants')
--   ),
--   targets as (
--     select 'permissions' as source, p.role, null::text as user_id,
--            null::text as user_name, to_jsonb(p.access) as access
--       from public.permissions p
--     union all
--     select 'users', u.role, u.user_id::text, u.name, to_jsonb(u.access)
--       from public.users u
--   )
--   select distinct t.source, t.role, t.user_id, t.user_name, pr.new_perm
--     from targets t
--     cross join pairs pr
--    where (coalesce(t.access, '[]'::jsonb) ? pr.has_perm or t.role = 'Owner')
--      and not (coalesce(t.access, '[]'::jsonb) ? pr.new_perm)
--    order by t.source, t.role, t.user_name, pr.new_perm;

do $$
declare
  pairs text[][] := array[
    ['Add Services',    'View Service Attendants'],
    ['Update Services', 'View Service Attendants'],
    ['Add Services',    'Create Service Attendants'],
    ['Update Services', 'Update Service Attendants'],
    ['Delete Services', 'Delete Service Attendants']
  ];
  tbl text;
  col_type text;
  i int;
begin
  foreach tbl in array array['permissions', 'users'] loop
    select data_type into col_type
      from information_schema.columns
     where table_schema = 'public'
       and table_name = tbl
       and column_name = 'access';

    for i in 1 .. array_length(pairs, 1) loop
      if col_type = 'ARRAY' then
        execute format(
          'update public.%I
              set access = array_append(coalesce(access, ''{}''::text[]), %L)
            where (coalesce(access, ''{}''::text[]) @> array[%L]::text[]
                   or role = ''Owner'')
              and not (coalesce(access, ''{}''::text[]) @> array[%L]::text[])',
          tbl, pairs[i][2], pairs[i][1], pairs[i][2]);
      elsif col_type = 'jsonb' then
        execute format(
          'update public.%I
              set access = coalesce(access, ''[]''::jsonb) || to_jsonb(%L::text)
            where (coalesce(access, ''[]''::jsonb) ? %L or role = ''Owner'')
              and not (coalesce(access, ''[]''::jsonb) ? %L)',
          tbl, pairs[i][2], pairs[i][1], pairs[i][2]);
      else
        raise notice 'public.%.access not found or of type %; skipped', tbl, col_type;
      end if;
    end loop;
  end loop;
end $$;
