-- Migration: Service Record permissions ("Create Service Record",
-- "Update Service Record", "View All Services")
--
-- Grants all three permissions to Owner and General Manager in both
-- public.permissions.access and public.users.access.
-- Idempotent: works whether access is text[] or jsonb, and safe to re-run.

do $$
declare
  perms text[] := array[
    'Create Service Record',
    'Update Service Record',
    'View All Services'
  ];
  tbl text;
  col_type text;
  perm text;
begin
  foreach tbl in array array['permissions', 'users'] loop
    select data_type into col_type
      from information_schema.columns
     where table_schema = 'public'
       and table_name = tbl
       and column_name = 'access';

    foreach perm in array perms loop
      if col_type = 'ARRAY' then
        execute format(
          'update public.%I
              set access = array_append(coalesce(access, ''{}''::text[]), %L)
            where role in (''Owner'', ''General Manager'')
              and not (coalesce(access, ''{}''::text[]) @> array[%L]::text[])',
          tbl, perm, perm);
      elsif col_type = 'jsonb' then
        execute format(
          'update public.%I
              set access = coalesce(access, ''[]''::jsonb) || to_jsonb(%L::text)
            where role in (''Owner'', ''General Manager'')
              and not (coalesce(access, ''[]''::jsonb) ? %L)',
          tbl, perm, perm);
      else
        raise notice 'public.%.access not found or of type %; skipped', tbl, col_type;
      end if;
    end loop;
  end loop;
end $$;
