-- Migration: Add optional description column to public.products.

ALTER TABLE public.products
  ADD COLUMN IF NOT EXISTS description text;
