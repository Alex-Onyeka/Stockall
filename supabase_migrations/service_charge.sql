-- Service Charge feature migration
-- Safe to run multiple times.

ALTER TABLE public.shops
  ADD COLUMN IF NOT EXISTS use_service_charge boolean DEFAULT false,
  ADD COLUMN IF NOT EXISTS service_charge_percent double precision;

ALTER TABLE public.receipts
  ADD COLUMN IF NOT EXISTS service_charge double precision;

UPDATE public.permissions
SET access = ARRAY(
  SELECT DISTINCT elem
  FROM unnest(
    COALESCE(access, ARRAY[]::text[]) || ARRAY['Manage Service Charge']::text[]
  ) AS elem
  ORDER BY elem
)
WHERE LOWER(role) = 'owner';
