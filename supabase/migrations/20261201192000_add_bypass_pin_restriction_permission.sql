-- Migration: Add 'Bypass Pin Restriction' permission to Owner and General Manager roles

DO $$
DECLARE
  access_col_type text;
  users_access_col_type text;
BEGIN
  -- 1. Update public.permissions table
  SELECT data_type
    INTO access_col_type
    FROM information_schema.columns
   WHERE table_schema = 'public'
     AND table_name = 'permissions'
     AND column_name = 'access';

  IF access_col_type = 'ARRAY' THEN
    UPDATE public.permissions
       SET access = array_append(COALESCE(access, ARRAY[]::text[]), 'Bypass Pin Restriction')
     WHERE role IN ('Owner', 'General Manager')
       AND NOT ('Bypass Pin Restriction' = ANY(COALESCE(access, ARRAY[]::text[])));
  ELSIF access_col_type = 'jsonb' THEN
    UPDATE public.permissions
       SET access = COALESCE(access, '[]'::jsonb) || '["Bypass Pin Restriction"]'::jsonb
     WHERE role IN ('Owner', 'General Manager')
       AND NOT (COALESCE(access, '[]'::jsonb) ? 'Bypass Pin Restriction');
  END IF;

  -- 2. Also update existing Owner and General Manager rows in public.users if they have an access column
  SELECT data_type
    INTO users_access_col_type
    FROM information_schema.columns
   WHERE table_schema = 'public'
     AND table_name = 'users'
     AND column_name = 'access';

  IF users_access_col_type = 'ARRAY' THEN
    UPDATE public.users
       SET access = array_append(COALESCE(access, ARRAY[]::text[]), 'Bypass Pin Restriction')
     WHERE role IN ('Owner', 'General Manager')
       AND NOT ('Bypass Pin Restriction' = ANY(COALESCE(access, ARRAY[]::text[])));
  ELSIF users_access_col_type = 'jsonb' THEN
    UPDATE public.users
       SET access = COALESCE(access, '[]'::jsonb) || '["Bypass Pin Restriction"]'::jsonb
     WHERE role IN ('Owner', 'General Manager')
       AND NOT (COALESCE(access, '[]'::jsonb) ? 'Bypass Pin Restriction');
  END IF;
END $$;
