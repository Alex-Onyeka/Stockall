-- Remove staff assignment columns from public.services
-- Staff assignment belongs on public.service_records (when creating a service record/sale).

begin;

alter table if exists public.services
  drop constraint if exists services_staff_assignment_check,
  drop constraint if exists services_staff_type_check;

drop index if exists public.idx_services_assigned_user_id;
drop index if exists public.idx_services_assigned_sub_staff_uuid;

alter table if exists public.services
  drop column if exists staff_id,
  drop column if exists staff_name,
  drop column if exists assigned_staff_type,
  drop column if exists assigned_user_id,
  drop column if exists assigned_sub_staff_uuid;

commit;
