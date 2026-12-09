-- Migration: Services permissions.
--
-- Role defaults live in public.permissions (role -> access); every user keeps
-- a copy in public.users.access. Neither is set by any other migration in
-- this repo. This gives each role and user a Services permission wherever it
-- already has the matching item permission:
--   'Add Items'    -> 'Add Services'
--   'Update Items' -> 'Update Services'
--   'Delete Items' -> 'Delete Services'
--   'Make Sale'    -> 'Update Service Status'
-- and gives role 'Owner' all four. It only appends what is missing, so
-- running it again changes nothing. It works whether access is text[] or jsonb.
--
-- Preview (read-only): run this first to see which roles and users would get
-- which new permission. It works for text[] and jsonb access columns.
--
--   with pairs(item_perm, service_perm) as (values
--     ('Add Items',    'Add Services'),
--     ('Update Items', 'Update Services'),
--     ('Delete Items', 'Delete Services'),
--     ('Make Sale',    'Update Service Status')
--   ),
--   targets as (
--     select 'permissions' as source, p.role, null::text as user_id,
--            null::text as user_name, to_jsonb(p.access) as access
--       from public.permissions p
--     union all
--     select 'users', u.role, u.user_id::text, u.name, to_jsonb(u.access)
--       from public.users u
--   )
--   select t.source, t.role, t.user_id, t.user_name, pr.service_perm
--     from targets t
--     cross join pairs pr
--    where (coalesce(t.access, '[]'::jsonb) ? pr.item_perm or t.role = 'Owner')
--      and not (coalesce(t.access, '[]'::jsonb) ? pr.service_perm)
--    order by t.source, t.role, t.user_name, pr.service_perm;

do $$
declare
  pairs text[][] := array[
    ['Add Items',    'Add Services'],
    ['Update Items', 'Update Services'],
    ['Delete Items', 'Delete Services'],
    ['Make Sale',    'Update Service Status']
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
