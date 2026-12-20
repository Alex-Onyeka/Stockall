-- ============================================================================
-- Stockall: customers.department_uuids (customers in several departments)
-- ============================================================================
-- The app now sends `department_uuids` on every customer insert/update
-- (TempCustomersClass.toJson). Without this column those syncs fail, so this
-- must be live before the app ships.
-- Additive and safe to re-run. Customers already in one department get it as
-- their list; `department_uuid` is left as it is (the app keeps it as the
-- first department for older app versions).
-- ============================================================================

ALTER TABLE public.customers
  ADD COLUMN IF NOT EXISTS department_uuids text[] NOT NULL DEFAULT '{}';

UPDATE public.customers
   SET department_uuids = array[department_uuid::text]
 WHERE department_uuid IS NOT NULL
   AND btrim(department_uuid::text) <> ''
   AND department_uuids = '{}';
