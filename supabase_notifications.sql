-- ============================================================
-- 3DMARKET — TABEL NOTIFICATIONS + SNAPSHOT WISHLIST
-- Jalankan file ini SETELAH supabase_setup.sql
-- ============================================================

-- ---------- NOTIFICATIONS ----------
create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references public.profiles(id) on delete cascade,
  type text default 'info',            -- info, order, catalog, system
  title text not null default '',
  body text not null default '',
  read boolean default false,
  created_at timestamptz default now()
);
alter table public.notifications enable row level security;

create policy "Public read notifications" on public.notifications
  for select using (is_admin() or user_id = auth.uid() or user_id is null);
create policy "Users create own notification" on public.notifications
  for insert with check (user_id = auth.uid());
create policy "Users update own notification" on public.notifications
  for update using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "Admin full notifications" on public.notifications
  using (is_admin()) with check (is_admin());

-- Seed notifikasi
insert into public.notifications (type, title, body, read, created_at) values
  ('order', 'Pembayaran diterima', 'Pesanan Cyberpunk Arm telah lunas. Kunci lisensi dikirim ke email Anda.', true, now() - interval '2 hours'),
  ('catalog', 'Aset baru dipublikasikan', 'Sci-Fi Mech Vanguard-X kini tersedia untuk dibeli.', true, now() - interval '1 day'),
  ('system', 'Promo Akhir Tahun', 'Diskon 15% untuk semua aset kategori Arsitektur berlaku minggu ini.', false, now() - interval '3 hours'),
  ('order', 'Pesan dalam antrean', 'Pesanan #ORD-20261109-8890 menunggu konfirmasi pembayaran.', false, now() - interval '20 hours');

-- ---------- WISHLIST SNAPSHOT ----------
-- Kolom snapshot supaya wishlist tidak rusak bila asetnya dihapus dari tabel assets.
alter table public.wishlists
  add column if not exists asset_title text default '',
  add column if not exists asset_price int default 0,
  add column if not exists asset_image_url text default '',
  add column if not exists asset_model_url text default '',
  add column if not exists asset_file_name text default '',
  add column if not exists asset_free boolean default false,
  add column if not exists asset_format text default '.glb';

-- ============================================================
-- TAMBAHKAN BLOK INI KE SUPABASE (jalankan di SQL Editor)
-- Update notifikasi: index + status baca broadcast per pengguna.
-- Aman dijalankan ulang tanpa menghapus data notifikasi lama.
-- ============================================================

create index if not exists notifications_user_created_idx
  on public.notifications (user_id, created_at desc);

-- Mempercepat pencarian pembeli/pengunduh suatu aset saat admin mengganti
-- model (untuk mengirim notifikasi update aset).
create index if not exists idx_order_items_asset
  on public.order_items (asset_id);

-- ---------- STATUS BACA NOTIFIKASI BROADCAST ----------
-- Notifikasi dengan user_id null adalah pengumuman global. Status baca
-- disimpan per pengguna agar tidak saling memengaruhi.
create table if not exists public.notification_reads (
  notification_id uuid references public.notifications(id) on delete cascade,
  user_id uuid references public.profiles(id) on delete cascade,
  read_at timestamptz default now(),
  primary key (notification_id, user_id)
);
alter table public.notification_reads enable row level security;

drop policy if exists "Users read own notification reads" on public.notification_reads;
create policy "Users read own notification reads" on public.notification_reads
  for select using (user_id = auth.uid() or is_admin());

drop policy if exists "Users insert own notification reads" on public.notification_reads;
create policy "Users insert own notification reads" on public.notification_reads
  for insert with check (user_id = auth.uid());

drop policy if exists "Users update own notification reads" on public.notification_reads;
create policy "Users update own notification reads" on public.notification_reads
  for update using (user_id = auth.uid()) with check (user_id = auth.uid());

drop policy if exists "Users delete own notification reads" on public.notification_reads;
create policy "Users delete own notification reads" on public.notification_reads
  for delete using (user_id = auth.uid());

-- ---------- PILIHAN UPDATE MODEL ASET ----------
-- Menyimpan keputusan pembeli saat admin merilis versi model baru:
-- adopt = true  -> memakai model terbaru,
-- adopt = false -> tetap memakai model lama, tanpa ditanya berulang.
create table if not exists public.asset_update_choices (
  user_id uuid references public.profiles(id) on delete cascade,
  asset_id uuid references public.assets(id) on delete cascade,
  chosen_model_url text not null default '',
  adopt boolean not null default false,
  updated_at timestamptz default now(),
  primary key (user_id, asset_id)
);
alter table public.asset_update_choices enable row level security;

drop policy if exists "Users read own asset update choices" on public.asset_update_choices;
create policy "Users read own asset update choices" on public.asset_update_choices
  for select using (user_id = auth.uid() or is_admin());

drop policy if exists "Users insert own asset update choices" on public.asset_update_choices;
create policy "Users insert own asset update choices" on public.asset_update_choices
  for insert with check (user_id = auth.uid());

drop policy if exists "Users update own asset update choices" on public.asset_update_choices;
create policy "Users update own asset update choices" on public.asset_update_choices
  for update using (user_id = auth.uid()) with check (user_id = auth.uid());
