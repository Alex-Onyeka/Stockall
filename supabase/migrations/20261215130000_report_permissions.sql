-- 20261215130000_report_permissions.sql
-- Preview (read-only): run this first.
--   with pairs(has_perm, new_perm) as (values
--     ('View General Report','View Business Sessions Report'),
--     ('View Receipt Sales Report','View Business Sessions Report'),
--     ('View Reports','View Services Report'),
--     ('View Sales','View Services Report'),
--     ('Make Sale','View Services Report'),
--     ('View Productions','View Production Report'),
--     ('View Invoice Sales Report','View Order Report'),
--     ('Manage Purchases','View Purchase Report'),
--     ('Manage Purchases','View Supplier Report'),
--     ('View Customers','View Customer Report'),
--     ('View Customers Account','View Customer Report'),
--     ('Employee Page','View Staff Report'),
--     ('View General Report','View Staff Report'),
--     ('View Expenses','View Expenses Report'),
--     ('View General Report','View Events Log'),
--     ('View General Report','View Error Log')),
--   targets as (
--     select 'permissions' as source, p.role, null::text as user_id,
--            null::text as user_name, to_jsonb(p.access) as access
--       from public.permissions p
--     union all
--     select 'users', u.role, u.user_id::text, u.name, to_jsonb(u.access)
--       from public.users u)
--   select distinct t.source, t.role, t.user_id, t.user_name, pr.new_perm
--     from targets t cross join pairs pr
--    where (t.role = 'Owner'
--           or (coalesce(t.access,'[]'::jsonb) ? pr.has_perm
--               and coalesce(t.access,'[]'::jsonb)
--                   ?| array['View Reports','View Sales','Make Sale']))
--      and not (coalesce(t.access,'[]'::jsonb) ? pr.new_perm)
--    order by 1, 2, 4, 5;
do $$
declare
  -- {permission held today, report permission to add}
  pairs text[][] := array[
    ['View General Report','View Business Sessions Report'],
    ['View Receipt Sales Report','View Business Sessions Report'],
    ['View Reports','View Services Report'],
    ['View Sales','View Services Report'],
    ['Make Sale','View Services Report'],
    ['View Productions','View Production Report'],
    ['View Invoice Sales Report','View Order Report'],
    ['Manage Purchases','View Purchase Report'],
    ['Manage Purchases','View Supplier Report'],
    ['View Customers','View Customer Report'],
    ['View Customers Account','View Customer Report'],
    ['Employee Page','View Staff Report'],
    ['View General Report','View Staff Report'],
    ['View Expenses','View Expenses Report'],
    ['View General Report','View Events Log'],
    ['View General Report','View Error Log']
  ];
  -- Any of these opens the Reports page today.
  reach text[] := array['View Reports','View Sales','Make Sale'];
  tbl text;
  col_type text;
  i int;
begin
  foreach tbl in array array['permissions','users'] loop
    select data_type into col_type from information_schema.columns
     where table_schema = 'public' and table_name = tbl and column_name = 'access';
    for i in 1 .. array_length(pairs, 1) loop
      if col_type = 'ARRAY' then
        execute format(
          'update public.%I
              set access = array_append(coalesce(access, ''{}''::text[]), %L)
            where (role = ''Owner''
                   or (coalesce(access, ''{}''::text[]) @> array[%L]::text[]
                       and coalesce(access, ''{}''::text[]) && %L::text[]))
              and not (coalesce(access, ''{}''::text[]) @> array[%L]::text[])',
          tbl, pairs[i][2], pairs[i][1], reach, pairs[i][2]);
      elsif col_type = 'jsonb' then
        execute format(
          'update public.%I
              set access = coalesce(access, ''[]''::jsonb) || to_jsonb(%L::text)
            where (role = ''Owner''
                   or (coalesce(access, ''[]''::jsonb) ? %L
                       and coalesce(access, ''[]''::jsonb) ?| %L::text[]))
              and not (coalesce(access, ''[]''::jsonb) ? %L)',
          tbl, pairs[i][2], pairs[i][1], reach, pairs[i][2]);
      else
        raise notice 'public.%.access not found or of type %; skipped', tbl, col_type;
      end if;
    end loop;
  end loop;
end $$;
