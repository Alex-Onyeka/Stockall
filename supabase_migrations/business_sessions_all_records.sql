-- Business Sessions: add session_uuid to remaining record tables
-- Safe to re-run (uses ADD COLUMN IF NOT EXISTS).

ALTER TABLE IF EXISTS public.invoices
  ADD COLUMN IF NOT EXISTS session_uuid text;

ALTER TABLE IF EXISTS public.orders
  ADD COLUMN IF NOT EXISTS session_uuid text;

ALTER TABLE IF EXISTS public.drafts
  ADD COLUMN IF NOT EXISTS session_uuid text;

ALTER TABLE IF EXISTS public.production_records
  ADD COLUMN IF NOT EXISTS session_uuid text;

ALTER TABLE IF EXISTS public.production_materials_usage
  ADD COLUMN IF NOT EXISTS session_uuid text;

ALTER TABLE IF EXISTS public.production_materials_item_history
  ADD COLUMN IF NOT EXISTS session_uuid text;

ALTER TABLE IF EXISTS public.production_item_history
  ADD COLUMN IF NOT EXISTS session_uuid text;

-- Helpful indexes for filtering session reports
CREATE INDEX IF NOT EXISTS idx_invoices_session_uuid
  ON public.invoices (session_uuid) WHERE session_uuid IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_orders_session_uuid
  ON public.orders (session_uuid) WHERE session_uuid IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_drafts_session_uuid
  ON public.drafts (session_uuid) WHERE session_uuid IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_production_records_session_uuid
  ON public.production_records (session_uuid) WHERE session_uuid IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_production_materials_usage_session_uuid
  ON public.production_materials_usage (session_uuid) WHERE session_uuid IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_production_materials_item_history_session_uuid
  ON public.production_materials_item_history (session_uuid) WHERE session_uuid IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_production_item_history_session_uuid
  ON public.production_item_history (session_uuid) WHERE session_uuid IS NOT NULL;
