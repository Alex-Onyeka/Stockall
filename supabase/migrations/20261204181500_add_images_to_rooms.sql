-- Migration: Add image_url and image_urls columns to public.rooms
-- Matches RoomClass in lib/classes/temp_rooms/room_class.dart

alter table public.rooms
  add column if not exists image_url text,
  add column if not exists image_urls jsonb default '[]'::jsonb;
