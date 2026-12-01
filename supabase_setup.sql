SB-Mid-server-la_.6k.CyNm6xwZDL1IUn-y_
-- ============================================================
-- 3DMARKET — Supabase SQL Setup (PostgreSQL)
-- Full schema, RLS policies, triggers, and seed data
-- Run this in Supabase SQL Editor
-- ============================================================

-- ────────────────────────────────────────────────────────────
-- 0. Extensions
-- ────────────────────────────────────────────────────────────
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ────────────────────────────────────────────────────────────
-- 1. TABLES
-- ────────────────────────────────────────────────────────────

-- 1a. profiles (extends auth.users)
CREATE TABLE IF NOT EXISTS public.profiles (
  id         UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  name       TEXT NOT NULL,
  email      TEXT NOT NULL,
  role       TEXT NOT NULL DEFAULT 'buyer'
             CHECK (role IN ('buyer', 'admin', 'creator')),
  avatar_url TEXT NOT NULL DEFAULT '',
  blocked    BOOLEAN NOT NULL DEFAULT false,
  studio     TEXT NOT NULL DEFAULT '',
  joined     TEXT NOT NULL DEFAULT '',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 1b. categories
CREATE TABLE IF NOT EXISTS public.categories (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name        TEXT NOT NULL,
  slug        TEXT UNIQUE NOT NULL,
  icon        TEXT NOT NULL DEFAULT 'view_in_ar',
  model_count INT NOT NULL DEFAULT 0,
  tags        TEXT[] NOT NULL DEFAULT '{}',
  active      BOOLEAN NOT NULL DEFAULT true,
  sort_order  INT NOT NULL DEFAULT 0,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 1c. assets (3D models catalog)
CREATE TABLE IF NOT EXISTS public.assets (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  title       TEXT NOT NULL,
  description TEXT NOT NULL DEFAULT '',
  price       INT NOT NULL DEFAULT 0,
  is_free     BOOLEAN NOT NULL DEFAULT false,
  category    TEXT NOT NULL DEFAULT 'Umum',
  format      TEXT NOT NULL DEFAULT '.glb',
  image_url   TEXT NOT NULL DEFAULT '',
  model_url   TEXT NOT NULL DEFAULT '',
  file_name   TEXT NOT NULL DEFAULT '',
  size_label  TEXT NOT NULL DEFAULT '—',
  creator     TEXT NOT NULL DEFAULT 'Studio 3DMarket',
  quads       TEXT NOT NULL DEFAULT '',
  dcc         TEXT NOT NULL DEFAULT '',
  texture     TEXT NOT NULL DEFAULT '',
  tags        TEXT[] NOT NULL DEFAULT '{}',
  rating      NUMERIC(3,1) NOT NULL DEFAULT 4.9,
  downloads   INT NOT NULL DEFAULT 0,
  sales       INT NOT NULL DEFAULT 0,
  active      BOOLEAN NOT NULL DEFAULT true,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 1d. orders
CREATE TABLE IF NOT EXISTS public.orders (
  id             UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id       TEXT UNIQUE NOT NULL,
  user_id        UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  status         TEXT NOT NULL DEFAULT 'pending'
                 CHECK (status IN ('pending', 'paid', 'cancelled')),
  payment_method TEXT NOT NULL DEFAULT 'QRIS',
  total          INT NOT NULL DEFAULT 0,
  service_fee    INT NOT NULL DEFAULT 2000,
  note           TEXT NOT NULL DEFAULT '',
  created_at     TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 1e. order_items
CREATE TABLE IF NOT EXISTS public.order_items (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_uuid  UUID NOT NULL REFERENCES public.orders(id) ON DELETE CASCADE,
  asset_id    UUID REFERENCES public.assets(id) ON DELETE SET NULL,
  title       TEXT NOT NULL,
  price       INT NOT NULL DEFAULT 0,
  license     TEXT NOT NULL DEFAULT 'Standard',
  license_key TEXT NOT NULL DEFAULT '',
  format      TEXT NOT NULL DEFAULT '.glb',
  creator     TEXT NOT NULL DEFAULT '',
  size_label  TEXT NOT NULL DEFAULT '',
  description TEXT NOT NULL DEFAULT '',
  model_url   TEXT NOT NULL DEFAULT ''
);

-- 1f. wishlists
CREATE TABLE IF NOT EXISTS public.wishlists (
  id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id    UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  asset_id   UUID NOT NULL REFERENCES public.assets(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (user_id, asset_id)
);

-- 1g. banners
CREATE TABLE IF NOT EXISTS public.banners (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  title       TEXT NOT NULL,
  target      TEXT NOT NULL DEFAULT '',
  date_range  TEXT NOT NULL DEFAULT '',
  image_url   TEXT NOT NULL DEFAULT '',
  active      BOOLEAN NOT NULL DEFAULT true,
  scheduled   BOOLEAN NOT NULL DEFAULT false,
  impressions INT NOT NULL DEFAULT 0,
  clicks      INT NOT NULL DEFAULT 0,
  note        TEXT NOT NULL DEFAULT '',
  sort_order  INT NOT NULL DEFAULT 0,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- ────────────────────────────────────────────────────────────
-- 2. INDEXES
-- ────────────────────────────────────────────────────────────
CREATE INDEX IF NOT EXISTS idx_assets_category   ON public.assets(category);
CREATE INDEX IF NOT EXISTS idx_assets_active     ON public.assets(active);
CREATE INDEX IF NOT EXISTS idx_assets_is_free    ON public.assets(is_free);
CREATE INDEX IF NOT EXISTS idx_orders_user_id    ON public.orders(user_id);
CREATE INDEX IF NOT EXISTS idx_orders_status     ON public.orders(status);
CREATE INDEX IF NOT EXISTS idx_order_items_order ON public.order_items(order_uuid);
CREATE INDEX IF NOT EXISTS idx_wishlists_user    ON public.wishlists(user_id);
CREATE INDEX IF NOT EXISTS idx_wishlists_asset   ON public.wishlists(asset_id);
CREATE INDEX IF NOT EXISTS idx_banners_active    ON public.banners(active);
CREATE INDEX IF NOT EXISTS idx_categories_active ON public.categories(active);
CREATE INDEX IF NOT EXISTS idx_categories_slug   ON public.categories(slug);

-- ────────────────────────────────────────────────────────────
-- 3. UPDATED_AT TRIGGER FUNCTION
-- ────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE TRIGGER trg_profiles_updated_at
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE OR REPLACE TRIGGER trg_assets_updated_at
  BEFORE UPDATE ON public.assets
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- ────────────────────────────────────────────────────────────
-- 4. AUTO-CREATE PROFILE ON AUTH SIGNUP
-- ────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO public.profiles (id, name, email, joined)
  VALUES (
    NEW.id,
    COALESCE(NEW.raw_user_meta_data->>'name', split_part(NEW.email, '@', 1)),
    NEW.email,
    to_char(now(), 'YYYY-MM-DD')
  );
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Drop if exists to avoid duplicate trigger error
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- ────────────────────────────────────────────────────────────
-- 5. HELPER: is_admin() function
-- ────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS BOOLEAN AS $$
BEGIN
  RETURN (
    (auth.jwt()->>'role') = 'admin'
    OR EXISTS (
      SELECT 1 FROM public.profiles
      WHERE id = auth.uid() AND role = 'admin'
    )
  );
END;
$$ LANGUAGE plpgsql STABLE SECURITY DEFINER;

-- ────────────────────────────────────────────────────────────
-- 6. ENABLE RLS ON ALL TABLES
-- ────────────────────────────────────────────────────────────
ALTER TABLE public.profiles    ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.categories  ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.assets      ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.orders      ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.order_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.wishlists   ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.banners     ENABLE ROW LEVEL SECURITY;

-- ────────────────────────────────────────────────────────────
-- 7. RLS POLICIES
-- ────────────────────────────────────────────────────────────

-- ═══ profiles ═══
CREATE POLICY "profiles: anyone can read"
  ON public.profiles FOR SELECT
  USING (true);

CREATE POLICY "profiles: user can update own"
  ON public.profiles FOR UPDATE
  USING (auth.uid() = id)
  WITH CHECK (auth.uid() = id);

CREATE POLICY "profiles: admin full access"
  ON public.profiles FOR ALL
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- Allow the trigger (SECURITY DEFINER) to insert via service role;
-- also allow users to insert their own row as fallback.
CREATE POLICY "profiles: user can insert own"
  ON public.profiles FOR INSERT
  WITH CHECK (auth.uid() = id);

-- ═══ categories ═══
CREATE POLICY "categories: anyone can read active"
  ON public.categories FOR SELECT
  USING (active = true OR public.is_admin());

CREATE POLICY "categories: admin full access"
  ON public.categories FOR ALL
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- ═══ assets ═══
CREATE POLICY "assets: anyone can read active"
  ON public.assets FOR SELECT
  USING (active = true OR public.is_admin());

CREATE POLICY "assets: admin full access"
  ON public.assets FOR ALL
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- ═══ orders ═══
CREATE POLICY "orders: user can read own"
  ON public.orders FOR SELECT
  USING (auth.uid() = user_id OR public.is_admin());

CREATE POLICY "orders: user can insert own"
  ON public.orders FOR INSERT
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY "orders: admin can update all"
  ON public.orders FOR UPDATE
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

CREATE POLICY "orders: admin can delete"
  ON public.orders FOR DELETE
  USING (public.is_admin());

-- ═══ order_items ═══
CREATE POLICY "order_items: user can read own"
  ON public.order_items FOR SELECT
  USING (
    public.is_admin()
    OR EXISTS (
      SELECT 1 FROM public.orders
      WHERE orders.id = order_items.order_uuid
        AND orders.user_id = auth.uid()
    )
  );

CREATE POLICY "order_items: user can insert via own order"
  ON public.order_items FOR INSERT
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.orders
      WHERE orders.id = order_items.order_uuid
        AND orders.user_id = auth.uid()
    )
    OR public.is_admin()
  );

CREATE POLICY "order_items: admin full access"
  ON public.order_items FOR ALL
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- ═══ wishlists ═══
CREATE POLICY "wishlists: user can read own"
  ON public.wishlists FOR SELECT
  USING (auth.uid() = user_id OR public.is_admin());

CREATE POLICY "wishlists: user can insert own"
  ON public.wishlists FOR INSERT
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY "wishlists: user can delete own"
  ON public.wishlists FOR DELETE
  USING (auth.uid() = user_id);

CREATE POLICY "wishlists: admin full access"
  ON public.wishlists FOR ALL
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- ═══ banners ═══
CREATE POLICY "banners: anyone can read active"
  ON public.banners FOR SELECT
  USING (active = true OR public.is_admin());

CREATE POLICY "banners: admin full access"
  ON public.banners FOR ALL
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- ────────────────────────────────────────────────────────────
-- 8. SEED DATA — Categories
-- ────────────────────────────────────────────────────────────
INSERT INTO public.categories (name, slug, icon, model_count, tags, active, sort_order) VALUES
  ('Karakter & Rigging',          'karakter-rigging',          'person',          24, ARRAY['character','rigging','humanoid','animation'],    true,  1),
  ('Sci-Fi & Cyberpunk',          'sci-fi-cyberpunk',          'rocket_launch',   18, ARRAY['sci-fi','cyberpunk','futuristic','space'],       true,  2),
  ('Arsitektur & Interior',       'arsitektur-interior',       'apartment',       32, ARRAY['architecture','interior','building','room'],     true,  3),
  ('Senjata & Properti Game',     'senjata-properti-game',     'sports_esports',  27, ARRAY['weapon','props','game','item'],                  true,  4),
  ('Kendaraan & Transportasi',    'kendaraan-transportasi',    'directions_car',  15, ARRAY['vehicle','car','transport','motorcycle'],        true,  5),
  ('Shader Material & Nodes',     'shader-material-nodes',     'texture',         41, ARRAY['shader','material','texture','nodes','pbr'],     true,  6),
  ('Eksperimental & Low-Poly',    'eksperimental-low-poly',    'auto_awesome',     9, ARRAY['experimental','low-poly','abstract','stylized'], false, 7)
ON CONFLICT (slug) DO NOTHING;

-- ────────────────────────────────────────────────────────────
-- 9. SEED DATA — Demo Assets
-- ────────────────────────────────────────────────────────────
INSERT INTO public.assets (
  title, description, price, is_free, category, format,
  image_url, model_url, file_name, size_label,
  creator, quads, dcc, texture, tags,
  rating, downloads, sales
) VALUES
(
  'Sci-Fi Helmet PBR',
  'Helmet futuristik dengan detail PBR tinggi, cocok untuk game FPS dan cinematic.',
  85000, false, 'Sci-Fi & Cyberpunk', '.glb',
  'https://images.unsplash.com/photo-1626379953822-baec19c3accd?w=800',
  '', 'scifi_helmet.glb', '14.2 MB',
  'Studio 3DMarket', '12,400', 'Blender 3.6', '4K PBR',
  ARRAY['sci-fi','helmet','pbr','game-ready'],
  4.9, 1240, 312
),
(
  'Medieval Sword Collection',
  'Koleksi 5 pedang medieval dengan texture PBR dan LOD.',
  65000, false, 'Senjata & Properti Game', '.glb',
  'https://images.unsplash.com/photo-1589656966895-2f33e7653819?w=800',
  '', 'medieval_swords.glb', '8.7 MB',
  'ArmoryWorks', '8,200', 'Maya 2024', '2K PBR',
  ARRAY['medieval','sword','weapon','game-ready'],
  4.7, 870, 198
),
(
  'Modern Living Room',
  'Interior ruang tamu modern lengkap dengan furniture dan lighting setup.',
  120000, false, 'Arsitektur & Interior', '.glb',
  'https://images.unsplash.com/photo-1586023492125-27b2c045efd7?w=800',
  '', 'modern_living.glb', '22.5 MB',
  'ArchVizPro', '45,000', 'Blender 3.6', '4K PBR',
  ARRAY['interior','living-room','modern','archviz'],
  4.8, 2100, 540
),
(
  'Robot Character Rigged',
  'Robot humanoid fully rigged dengan blend shapes dan IK setup.',
  95000, false, 'Karakter & Rigging', '.glb',
  'https://images.unsplash.com/photo-1485827404703-89b55fcc595e?w=800',
  '', 'robot_rigged.glb', '18.3 MB',
  'Studio 3DMarket', '22,100', 'Blender 3.6', '4K PBR',
  ARRAY['robot','character','rigged','animation'],
  4.9, 1580, 420
),
(
  'Low-Poly Tree Pack',
  'Paket 12 pohon low-poly stylized untuk game mobile.',
  0, true, 'Eksperimental & Low-Poly', '.glb',
  'https://images.unsplash.com/photo-1502082553048-f009c37129b9?w=800',
  '', 'lowpoly_trees.glb', '2.1 MB',
  'Studio 3DMarket', '1,200', 'Blender 3.6', 'Vertex Color',
  ARRAY['low-poly','tree','nature','free','stylized'],
  4.6, 5400, 0
),
(
  'Cyberpunk City Block',
  'Modular city block cyberpunk dengan neon signs dan hologram props.',
  150000, false, 'Sci-Fi & Cyberpunk', '.glb',
  'https://images.unsplash.com/photo-1515705576963-95cad62945b6?w=800',
  '', 'cyberpunk_city.glb', '35.8 MB',
  'NeonForge Studio', '68,000', 'Blender 3.6', '4K PBR + Emissive',
  ARRAY['cyberpunk','city','modular','neon','environment'],
  5.0, 3200, 780
),
(
  'SUV Off-Road Vehicle',
  'SUV off-road detail tinggi dengan interior dan suspensi rigged.',
  110000, false, 'Kendaraan & Transportasi', '.glb',
  'https://images.unsplash.com/photo-1519641471654-76ce0107ad1b?w=800',
  '', 'suv_offroad.glb', '28.4 MB',
  'AutoMesh3D', '34,500', 'Maya 2024', '4K PBR',
  ARRAY['vehicle','suv','car','off-road'],
  4.8, 920, 215
),
(
  'PBR Material Pack Vol.1',
  'Koleksi 20 material PBR: metal, kayu, batu, fabric, dan concrete.',
  45000, false, 'Shader Material & Nodes', '.blend',
  'https://images.unsplash.com/photo-1558618666-fcd25c85f82e?w=800',
  '', 'pbr_materials_v1.blend', '156 MB',
  'MaterialLab', '0', 'Blender 3.6', '4K Tileable',
  ARRAY['material','pbr','texture','shader','nodes'],
  4.7, 4600, 1050
);

-- ────────────────────────────────────────────────────────────
-- 10. SEED DATA — Banners
-- ────────────────────────────────────────────────────────────
INSERT INTO public.banners (title, target, date_range, image_url, active, scheduled, impressions, clicks, note, sort_order) VALUES
(
  'Grand Launch 3DMarket',
  '/promo/grand-launch',
  '2026-11-01 – 2026-12-31',
  'https://images.unsplash.com/photo-1633356122544-f134324a6cee?w=1200',
  true, false, 15200, 1340,
  'Banner utama homepage launch event',
  1
),
(
  'Diskon Akhir Tahun 30%',
  '/promo/year-end-sale',
  '2026-12-15 – 2026-12-31',
  'https://images.unsplash.com/photo-1607082349566-187342175e2f?w=1200',
  true, false, 8700, 620,
  'Year-end sale banner',
  2
),
(
  'Free Asset Mingguan',
  '/promo/free-weekly',
  '2026-11-01 – 2027-03-31',
  'https://images.unsplash.com/photo-1620641788421-7a1c342ea42e?w=1200',
  true, false, 22400, 3100,
  'Rotating free asset setiap minggu',
  3
),
(
  'Creator Program — Daftar Sekarang',
  '/creator/register',
  '2027-01-01 – 2027-06-30',
  'https://images.unsplash.com/photo-1558618666-fcd25c85f82e?w=1200',
  false, true, 0, 0,
  'Scheduled: program creator baru Q1 2027',
  4
);

-- ────────────────────────────────────────────────────────────
-- 11. STORAGE BUCKETS (optional — run if needed)
-- ────────────────────────────────────────────────────────────
-- Uncomment below to create storage buckets for 3D models and images.
--
-- INSERT INTO storage.buckets (id, name, public) VALUES ('avatars', 'avatars', true);
-- INSERT INTO storage.buckets (id, name, public) VALUES ('assets', 'assets', true);
-- INSERT INTO storage.buckets (id, name, public) VALUES ('banners', 'banners', true);
--
-- CREATE POLICY "avatars: public read"
--   ON storage.objects FOR SELECT
--   USING (bucket_id = 'avatars');
--
-- CREATE POLICY "avatars: user upload own"
--   ON storage.objects FOR INSERT
--   WITH CHECK (bucket_id = 'avatars' AND auth.uid()::text = (storage.foldername(name))[1]);
--
-- CREATE POLICY "assets: public read"
--   ON storage.objects FOR SELECT
--   USING (bucket_id = 'assets');
--
-- CREATE POLICY "assets: admin upload"
--   ON storage.objects FOR INSERT
--   WITH CHECK (bucket_id = 'assets' AND public.is_admin());
--
-- CREATE POLICY "banners: public read"
--   ON storage.objects FOR SELECT
--   USING (bucket_id = 'banners');
--
-- CREATE POLICY "banners: admin upload"
--   ON storage.objects FOR INSERT
--   WITH CHECK (bucket_id = 'banners' AND public.is_admin());

-- ════════════════════════════════════════════════════════════
-- DONE. Run this in Supabase SQL Editor.
-- ════════════════════════════════════════════════════════════
