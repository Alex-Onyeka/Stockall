-- Add multiple prices and set_custom_price support to public.services
-- Mirrors the products pricing technique (ProductPricesClass list + set_custom_price toggle).

begin;

alter table if exists public.services
  add column if not exists set_custom_price boolean not null default false,
  add column if not exists use_multiple_prices boolean not null default false,
  add column if not exists prices_list jsonb not null default '[]'::jsonb;

commit;
