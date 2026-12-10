-- Business Sessions (Manual / Scheduled Open & Close) Migration
-- Safe to run multiple times (uses IF NOT EXISTS).
-- Preserves existing close_sale_time column on shops for backward compatibility.

-- 1. Shop-level configuration columns
ALTER TABLE public.shops
  ADD COLUMN IF NOT EXISTS enable_business_sessions boolean DEFAULT false,
  ADD COLUMN IF NOT EXISTS business_open_rule text DEFAULT 'manual',
  ADD COLUMN IF NOT EXISTS business_close_rule text DEFAULT 'manual',
  ADD COLUMN IF NOT EXISTS auto_open_time text,
  ADD COLUMN IF NOT EXISTS auto_close_time text,
  ADD COLUMN IF NOT EXISTS session_controlled_records text[];

-- 2. Business Sessions table (per shop, optionally per department)
CREATE TABLE IF NOT EXISTS public.business_sessions (
  uuid text PRIMARY KEY,
  shop_id bigint NOT NULL,
  department_uuid text,
  department_name text,
  opened_at timestamptz NOT NULL,
  opened_by_user_id text,
  opened_by_name text,
  closed_at timestamptz,
  closed_by_user_id text,
  closed_by_name text,
  status text NOT NULL DEFAULT 'open',
  open_mode text DEFAULT 'manual',
  close_mode text,
  updated_at timestamptz DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_business_sessions_shop_opened
  ON public.business_sessions (shop_id, opened_at DESC);

-- Prevent two open sessions simultaneously for the same shop + department
CREATE UNIQUE INDEX IF NOT EXISTS idx_one_open_session_per_dept
  ON public.business_sessions (shop_id, COALESCE(department_uuid, '__MAIN__'))
  WHERE status = 'open';

-- 3. Nullable session_uuid column on controlled record tables
ALTER TABLE public.receipts
  ADD COLUMN IF NOT EXISTS session_uuid text;
CREATE INDEX IF NOT EXISTS idx_receipts_session_uuid
  ON public.receipts (session_uuid);

ALTER TABLE public.expenses
  ADD COLUMN IF NOT EXISTS session_uuid text;
CREATE INDEX IF NOT EXISTS idx_expenses_session_uuid
  ON public.expenses (session_uuid);

ALTER TABLE public.purchases
  ADD COLUMN IF NOT EXISTS session_uuid text;
CREATE INDEX IF NOT EXISTS idx_purchases_session_uuid
  ON public.purchases (session_uuid);

ALTER TABLE public.customer_account_receipts
  ADD COLUMN IF NOT EXISTS session_uuid text;
CREATE INDEX IF NOT EXISTS idx_customer_account_receipts_session_uuid
  ON public.customer_account_receipts (session_uuid);

ALTER TABLE public.booking_records
  ADD COLUMN IF NOT EXISTS session_uuid text;
CREATE INDEX IF NOT EXISTS idx_booking_records_session_uuid
  ON public.booking_records (session_uuid);

ALTER TABLE public.inventory_updates
  ADD COLUMN IF NOT EXISTS session_uuid text;
CREATE INDEX IF NOT EXISTS idx_inventory_updates_session_uuid
  ON public.inventory_updates (session_uuid);
