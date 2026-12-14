-- Migration: Separate Service Categories (mirrors room_categories)
--
-- Services use their own categories table instead of sharing item categories.
-- Idempotent: safe to re-run.

create table if not exists public.service_categories (
  uuid text primary key,
  shop_id bigint not null,
  name text not null,
  department_id text,
  department_name text,
  created_at timestamptz not null default now(),
  updated_at timestamptz
);

alter table public.service_categories
  add column if not exists shop_id bigint,
  add column if not exists name text,
  add column if not exists department_id text,
  add column if not exists department_name text,
  add column if not exists created_at timestamptz default now(),
  add column if not exists updated_at timestamptz;

create index if not exists idx_service_categories_shop
  on public.service_categories (shop_id, name);
