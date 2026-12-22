-- Allow 'service' document templates (for Service Record summaries and
-- service payment/refund receipts) and backfill from each shop's saved
-- 'receipt' template so existing shops keep their branding until edited.

do $$
declare
  c_name text;
begin
  for c_name in
    select conname
      from pg_constraint
     where conrelid = 'public.document_templates'::regclass
       and contype = 'c'
       and pg_get_constraintdef(oid) ilike '%document_type%'
  loop
    execute format('alter table public.document_templates drop constraint %I', c_name);
  end loop;
end $$;

alter table public.document_templates
  add constraint document_templates_document_type_check
  check (
    document_type in (
      'invoice',
      'purchase',
      'order',
      'receipt',
      'expense',
      'docket',
      'report',
      'booking',
      'service'
    )
  );

insert into public.document_templates (
  shop_id,
  document_type,
  format,
  layout,
  show_logo,
  show_name,
  logo_size,
  show_address,
  show_phone,
  show_email,
  show_facebook,
  show_instagram,
  closing_remark,
  created_at,
  updated_at
)
select
  shop_id,
  'service',
  format,
  layout,
  show_logo,
  show_name,
  logo_size,
  show_address,
  show_phone,
  show_email,
  show_facebook,
  show_instagram,
  closing_remark,
  now(),
  now()
from public.document_templates
where document_type = 'receipt'
on conflict (shop_id, document_type, format) do nothing;
