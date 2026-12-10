-- Manage Online Cart feature migration
-- Safe to run multiple times.

ALTER TABLE IF EXISTS public.shops
  ADD COLUMN IF NOT EXISTS manage_online_cart boolean DEFAULT false,
  ADD COLUMN IF NOT EXISTS allow_close_with_open_carts boolean DEFAULT false;

ALTER TABLE IF EXISTS public.receipts
  ADD COLUMN IF NOT EXISTS checkout_staff_uuid text,
  ADD COLUMN IF NOT EXISTS checkout_staff_name text;

ALTER TABLE IF EXISTS public.invoices
  ADD COLUMN IF NOT EXISTS checkout_staff_uuid text,
  ADD COLUMN IF NOT EXISTS checkout_staff_name text;

ALTER TABLE IF EXISTS public.orders
  ADD COLUMN IF NOT EXISTS checkout_staff_uuid text,
  ADD COLUMN IF NOT EXISTS checkout_staff_name text;

CREATE TABLE IF NOT EXISTS public.online_carts (
  uuid text PRIMARY KEY,
  shop_id bigint NOT NULL,
  department_uuid text,
  department_name text,
  staff_id text,
  staff_name text,
  cart_name text,
  payload jsonb NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_online_carts_shop_id
  ON public.online_carts (shop_id);

CREATE INDEX IF NOT EXISTS idx_online_carts_shop_dept
  ON public.online_carts (shop_id, department_uuid);

-- Grant default permissions to Owner and General Manager
UPDATE public.permissions
SET access = ARRAY(
  SELECT DISTINCT elem
  FROM unnest(
    COALESCE(access, ARRAY[]::text[]) || ARRAY[
      'Toggle Manage Online Cart',
      'View All Online Carts'
    ]::text[]
  ) AS elem
  ORDER BY elem
)
WHERE LOWER(role) IN ('owner', 'general manager');
