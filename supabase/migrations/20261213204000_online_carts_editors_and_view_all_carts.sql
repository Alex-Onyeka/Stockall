-- Migration: Add editor tracking columns to public.online_carts and
-- standardize the "View All Carts" permission across public.permissions
-- and public.users.

-- 1. Track who edited each online cart (full editor history + latest editor).
alter table public.online_carts
  add column if not exists edited_by jsonb not null default '[]'::jsonb,
  add column if not exists last_edited_by_uuid text,
  add column if not exists last_edited_by_name text,
  add column if not exists last_edited_at timestamptz;

-- 2. Rename any legacy 'View All Online Carts' permission to 'View All Carts'
--    and grant 'View All Carts' by default to Owner and General Manager roles
--    (and users with those roles). Works whether access is text[] or jsonb.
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
      -- Replace 'View All Online Carts' with 'View All Carts' where present.
      execute format(
        'update public.%I
            set access = array_replace(access, %L, %L)
          where %L = any(coalesce(access, array[]::text[]))',
        tbl,
        'View All Online Carts',
        'View All Carts',
        'View All Online Carts'
      );

      -- Grant 'View All Carts' to Owner and General Manager if missing.
      execute format(
        'update public.%I
            set access = array_append(coalesce(access, array[]::text[]), %L)
          where role in (%L, %L)
            and not (%L = any(coalesce(access, array[]::text[])))',
        tbl,
        'View All Carts',
        'Owner',
        'General Manager',
        'View All Carts'
      );
    elsif col_type = 'jsonb' then
      -- Replace 'View All Online Carts' with 'View All Carts' where present.
      execute format(
        'update public.%I
            set access = (
              select coalesce(jsonb_agg(
                case when elem = to_jsonb(%L::text) then to_jsonb(%L::text) else elem end
              ), ''[]''::jsonb)
              from jsonb_array_elements(coalesce(access, ''[]''::jsonb)) as elem
            )
          where coalesce(access, ''[]''::jsonb) ? %L',
        tbl,
        'View All Online Carts',
        'View All Carts',
        'View All Online Carts'
      );

      -- Grant 'View All Carts' to Owner and General Manager if missing.
      execute format(
        'update public.%I
            set access = coalesce(access, ''[]''::jsonb) || to_jsonb(%L::text)
          where role in (%L, %L)
            and not (coalesce(access, ''[]''::jsonb) ? %L)',
        tbl,
        'View All Carts',
        'Owner',
        'General Manager',
        'View All Carts'
      );
    end if;
  end loop;
end $$;
