-- Per-action PIN rules for Manage Cart Operations (track_cart).
-- Keys: deduct_item_qty, delete_item, clear_cart, delete_cart, rename_cart,
--       delete_sales_terminal, remove_sub_staff_from_terminal, add_sub_staff_to_terminal
-- Values: 'none' | 'active_staff' | 'admin'
ALTER TABLE public.shops
  ADD COLUMN IF NOT EXISTS cart_pin_rules jsonb;

-- Backfill all shops with Manage Cart Operations (track_cart = true) enabled,
-- preserving any already-saved custom rules.
UPDATE public.shops
SET cart_pin_rules = jsonb_build_object(
  'deduct_item_qty', 'active_staff',
  'delete_item', 'active_staff',
  'clear_cart', 'admin',
  'delete_cart', 'admin',
  'rename_cart', 'active_staff',
  'delete_sales_terminal', 'admin',
  'remove_sub_staff_from_terminal', 'active_staff',
  'add_sub_staff_to_terminal', 'active_staff'
) || COALESCE(cart_pin_rules, '{}'::jsonb)
WHERE track_cart = true;
