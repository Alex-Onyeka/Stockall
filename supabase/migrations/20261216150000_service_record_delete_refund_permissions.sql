-- Migration: Separate permissions to delete a service booking and to refund it.
--
-- Until now 'Update Service Record' allowed both. Gives each role
-- (public.permissions.access) and user (public.users.access) the new
-- permissions wherever it already has it, so nobody loses anything:
--   'Update Service Record' -> 'Delete Service Record', 'Refund Service Record'
-- and gives role 'Owner' both. It only appends what is missing, so running it
-- again changes nothing. It works whether access is text[] or jsonb.
--
-- Preview (read-only): run this first to see which roles and users would get
-- which new permission. It works for text[] and jsonb access columns.
--
--   with pairs(has_perm, new_perm) as (values
--     ('Update Service Record', 'Delete Service Record'),
--     ('Update Service Record', 'Refund Service Record')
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
    ['Update Service Record', 'Delete Service Record'],
    ['Update Service Record', 'Refund Service Record']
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
