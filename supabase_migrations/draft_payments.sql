-- Adds installment payments column to drafts table for partial/installmental draft payments.
ALTER TABLE public.drafts
ADD COLUMN IF NOT EXISTS payments jsonb DEFAULT '[]'::jsonb;
