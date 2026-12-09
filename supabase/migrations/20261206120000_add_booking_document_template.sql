-- Migration: Booking document template (booking payment and refund
-- receipts, and the booking summary). Safe to re-run.

-- 1. Allow 'booking' as a document type. Drops whatever check covers
--    document_type (whatever its name), then adds the new one.
DO $$
DECLARE c record;
BEGIN
  FOR c IN
    SELECT conname FROM pg_constraint
    WHERE conrelid = 'public.document_templates'::regclass
      AND contype = 'c'
      AND pg_get_constraintdef(oid) LIKE '%document_type%'
  LOOP
    EXECUTE format(
      'ALTER TABLE public.document_templates DROP CONSTRAINT %I', c.conname);
  END LOOP;
END $$;

ALTER TABLE public.document_templates
  ADD CONSTRAINT document_templates_document_type_check
  CHECK (document_type IN
    ('invoice','purchase','order','receipt','expense','docket','report','booking'));

-- 2. Shops with Manage Hotel on printed booking receipts with their
--    Receipt template until now: copy each one's receipt rows (A4 and
--    roll) as its booking rows. Never overwrites a row. created_at and
--    updated_at take the table defaults (now()).
--    Every other shop gets no row: the app uses its Receipt template
--    until it saves a Booking one (bookingTemplateFromReceipt in
--    lib/services/documents/document_template_rules.dart).
--    Skipped when shops has no manage_hotel column yet.
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'shops'
      AND column_name = 'manage_hotel'
  ) THEN
    RAISE NOTICE 'shops.manage_hotel not found: booking templates not backfilled';
    RETURN;
  END IF;

  EXECUTE $sql$
    INSERT INTO public.document_templates
      (shop_id, document_type, format, layout, show_logo, show_name, logo_size,
       show_address, show_phone, show_email, show_facebook, show_instagram,
       closing_remark)
    SELECT r.shop_id, 'booking', r.format, r.layout, r.show_logo, r.show_name,
           r.logo_size, r.show_address, r.show_phone, r.show_email,
           r.show_facebook, r.show_instagram, r.closing_remark
    FROM public.document_templates r
    JOIN public.shops s ON s.shop_id = r.shop_id
    WHERE r.document_type = 'receipt'
      AND s.manage_hotel IS TRUE
    ON CONFLICT (shop_id, document_type, format) DO NOTHING
  $sql$;
END $$;
