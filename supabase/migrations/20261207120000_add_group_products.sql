-- Group Products: a product that is a bundle of other products
-- ("Food Basket"), sold as one line. Selling it deducts its items.
--
-- group_product_items is a list of
--   { product_uuid, product_name, quantity, unit_uuid, unit_name,
--     unit_conversion }
--
-- Apply this before releasing an app build that can save a Group
-- Product: that build sends these columns for group products only.
alter table public.products
  add column if not exists is_group_product boolean not null default false,
  add column if not exists group_product_items jsonb not null default '[]'::jsonb,
  add column if not exists group_product_use_sum_price boolean not null default false,
  add column if not exists group_product_show_items boolean not null default false;
