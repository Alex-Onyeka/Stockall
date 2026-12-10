-- Business Sessions: add per-department open/close schedule overrides on shops
ALTER TABLE IF EXISTS public.shops
  ADD COLUMN IF NOT EXISTS department_session_schedules jsonb;
