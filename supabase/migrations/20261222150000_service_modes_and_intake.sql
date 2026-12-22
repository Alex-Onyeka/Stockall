-- Add service timing modes, concurrent booking support, drop-off claim tags / intake notes,
-- and bundled extra services on service records.
ALTER TABLE public.services
  ADD COLUMN IF NOT EXISTS timing_mode text,
  ADD COLUMN IF NOT EXISTS allow_concurrent boolean;

ALTER TABLE public.service_records
  ADD COLUMN IF NOT EXISTS tag_number text,
  ADD COLUMN IF NOT EXISTS intake_notes text,
  ADD COLUMN IF NOT EXISTS extra_services jsonb;
