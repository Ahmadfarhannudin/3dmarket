-- Avatar profile photo storage for 3DMARKET
-- Run in Supabase SQL Editor to create the public `avatars` bucket and
-- allow each user to upload and manage their own avatar files.

-- Create public bucket so profile images can be fetched without an API key.
INSERT INTO storage.buckets (id, name, public)
VALUES ('avatars', 'avatars', true)
ON CONFLICT (id) DO NOTHING;

-- Anyone can read avatar objects.
CREATE POLICY "avatars: public read"
  ON storage.objects FOR SELECT
  USING (bucket_id = 'avatars');

-- A user can upload an avatar only inside a folder named after their UUID.
CREATE POLICY "avatars: user upload own"
  ON storage.objects FOR INSERT
  WITH CHECK (bucket_id = 'avatars' AND auth.uid()::text = (storage.foldername(name))[1]);

-- A user can update their own avatar objects.
CREATE POLICY "avatars: user update own"
  ON storage.objects FOR UPDATE
  USING (bucket_id = 'avatars' AND auth.uid()::text = (storage.foldername(name))[1]);

-- A user can delete their own avatar objects.
CREATE POLICY "avatars: user delete own"
  ON storage.objects FOR DELETE
  USING (bucket_id = 'avatars' AND auth.uid()::text = (storage.foldername(name))[1]);
