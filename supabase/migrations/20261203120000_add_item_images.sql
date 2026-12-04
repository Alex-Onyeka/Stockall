-- Migration: Add support for item images (shops setting + products + storage_products + storage bucket)

-- 1. Add general setting flag to shops
ALTER TABLE public.shops
  ADD COLUMN IF NOT EXISTS use_item_images BOOLEAN NOT NULL DEFAULT FALSE;

-- 2. Add image_url and image_urls columns to products
ALTER TABLE public.products
  ADD COLUMN IF NOT EXISTS image_url TEXT,
  ADD COLUMN IF NOT EXISTS image_urls TEXT[] NOT NULL DEFAULT '{}';

-- 3. Add image_url and image_urls columns to storage_products
ALTER TABLE public.storage_products
  ADD COLUMN IF NOT EXISTS image_url TEXT,
  ADD COLUMN IF NOT EXISTS image_urls TEXT[] NOT NULL DEFAULT '{}';

-- 4. Create public storage bucket for item images (if it does not exist)
INSERT INTO storage.buckets (id, name, public)
VALUES ('item-images', 'item-images', true)
ON CONFLICT (id) DO UPDATE SET public = true;

-- 5. Storage RLS policies for 'item-images' bucket
-- Allow public read access to item images
DROP POLICY IF EXISTS "Public read access for item-images" ON storage.objects;
CREATE POLICY "Public read access for item-images"
  ON storage.objects
  FOR SELECT
  TO public
  USING (bucket_id = 'item-images');

-- Allow authenticated users to upload item images
DROP POLICY IF EXISTS "Authenticated users can upload item-images" ON storage.objects;
CREATE POLICY "Authenticated users can upload item-images"
  ON storage.objects
  FOR INSERT
  TO authenticated
  WITH CHECK (bucket_id = 'item-images');

-- Allow authenticated users to update item images
DROP POLICY IF EXISTS "Authenticated users can update item-images" ON storage.objects;
CREATE POLICY "Authenticated users can update item-images"
  ON storage.objects
  FOR UPDATE
  TO authenticated
  USING (bucket_id = 'item-images');

-- Allow authenticated users to delete item images
DROP POLICY IF EXISTS "Authenticated users can delete item-images" ON storage.objects;
CREATE POLICY "Authenticated users can delete item-images"
  ON storage.objects
  FOR DELETE
  TO authenticated
  USING (bucket_id = 'item-images');
