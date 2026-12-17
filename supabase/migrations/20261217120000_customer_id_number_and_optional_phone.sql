-- Migration: Add optional customer ID number (for hotel check-in etc.)
-- and make phone number optional on public.customers.

ALTER TABLE public.customers
  ADD COLUMN IF NOT EXISTS id_number text;

ALTER TABLE public.customers
  ALTER COLUMN phone DROP NOT NULL;
