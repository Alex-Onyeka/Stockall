-- Migration: Document templates (one row per shop, document type and format)
-- The old template columns on shops stay (Alex decides later).

-- 1. Table
CREATE TABLE IF NOT EXISTS public.document_templates (
  shop_id        BIGINT      NOT NULL,
  document_type  TEXT        NOT NULL CHECK (document_type IN
                   ('invoice','purchase','order','receipt','expense','docket','report')),
  format         TEXT        NOT NULL CHECK (format IN ('a4','roll')),
  layout         TEXT        NOT NULL DEFAULT 'standard'
                   CHECK (layout IN ('standard','centred','compact','left')),
  show_logo      BOOLEAN     NOT NULL DEFAULT TRUE,
  show_name      BOOLEAN     NOT NULL DEFAULT TRUE,
  logo_size      TEXT        NOT NULL DEFAULT 'medium'
                   CHECK (logo_size IN ('small','medium','large')),
  show_address   BOOLEAN     NOT NULL DEFAULT FALSE,
  show_phone     BOOLEAN     NOT NULL DEFAULT FALSE,
  show_email     BOOLEAN     NOT NULL DEFAULT TRUE,
  show_facebook  BOOLEAN     NOT NULL DEFAULT FALSE,
  show_instagram BOOLEAN     NOT NULL DEFAULT FALSE,
  closing_remark TEXT,
  created_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (shop_id, document_type, format),
  CONSTRAINT document_templates_logo_or_name CHECK (show_logo OR show_name)
);

-- 2. Copy existing shops' settings (safe to re-run; never overwrites a row).
--    Same rules as legacyDocumentTemplate in
--    lib/services/documents/document_template_rules.dart.
INSERT INTO public.document_templates
  (shop_id, document_type, format, layout, show_logo, show_name,
   show_address, show_phone, show_email, show_facebook, show_instagram,
   closing_remark)
SELECT s.shop_id, t.document_type, f.format,
  CASE f.format WHEN 'a4' THEN 'standard' ELSE 'centred' END,
  -- dockets and reports never showed a logo: keep their look
  t.document_type NOT IN ('docket','report'),
  CASE WHEN t.document_type IN ('docket','report') THEN TRUE
       ELSE COALESCE(s.show_shop_name, TRUE) END,
  CASE t.document_type WHEN 'docket' THEN FALSE
       WHEN 'report' THEN COALESCE(s.show_address, TRUE)
       ELSE COALESCE(s.show_address, FALSE) END,
  CASE t.document_type WHEN 'docket' THEN FALSE
       WHEN 'report' THEN COALESCE(s.show_phone, TRUE)
       ELSE COALESCE(s.show_phone, FALSE) END,
  CASE t.document_type WHEN 'docket' THEN FALSE
       ELSE COALESCE(s.show_email, TRUE) END,
  t.document_type NOT IN ('docket','report') AND COALESCE(s.show_facebook_top, FALSE),
  t.document_type NOT IN ('docket','report') AND COALESCE(s.show_insta_top, FALSE),
  CASE
    WHEN t.document_type IN ('receipt','invoice','order','docket')
      THEN COALESCE(NULLIF(btrim(s.bottom_text), ''), 'Thank you for shopping with us')
    WHEN t.document_type IN ('purchase','expense')
      THEN NULLIF(btrim(s.bottom_text), '')
    ELSE NULL  -- reports have no remark today
  END
FROM public.shops s
CROSS JOIN (VALUES ('invoice'),('purchase'),('order'),('receipt'),
                   ('expense'),('docket'),('report')) AS t(document_type)
CROSS JOIN (VALUES ('a4'),('roll')) AS f(format)
ON CONFLICT (shop_id, document_type, format) DO NOTHING;
