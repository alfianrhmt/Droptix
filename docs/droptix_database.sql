-- =============================================================================
-- DROPTIX — Complete Database Schema & Seed Script (PostgreSQL 16)
-- =============================================================================
-- Proyek Besar UAS: Droptix (Agregator Tiket Resell Limited, Last-Minute & Voucher)
-- Gabungan seluruh migrasi (001_init.sql s.d. 011_voucher_templates.sql) + data awal.
--
-- Cara menjalankan (psql / pgAdmin / DBeaver):
--   1. Buat database kosong: CREATE DATABASE droptix;
--   2. Jalankan berkas ini:  psql -U postgres -d droptix -f droptix_database.sql
-- =============================================================================

BEGIN;

-- Ekstensi trigram untuk pencarian fuzzy nama event & venue
CREATE EXTENSION IF NOT EXISTS pg_trgm;

-- =============================================================================
-- 1. STRUKTUR TABEL (DDL) — 14 TABEL UTAMA
-- =============================================================================

-- 1.1 Pengguna (Pembeli, Penjual, dan Admin berbasis RBAC)
CREATE TABLE IF NOT EXISTS users (
  id               SERIAL PRIMARY KEY,
  username         VARCHAR(30)  NOT NULL,
  nama             VARCHAR(80)  NOT NULL,
  email            VARCHAR(120) NOT NULL UNIQUE,
  password_hash    TEXT         NOT NULL,
  no_wa            VARCHAR(20),                                  -- format 62xxxxxxxxxx
  kota             VARCHAR(60),
  foto_url         TEXT,
  role             VARCHAR(16)  NOT NULL DEFAULT 'user'
                   CHECK (role IN ('user', 'admin')),
  setuju_syarat_at TIMESTAMPTZ  NOT NULL DEFAULT now(),
  banned_at        TIMESTAMPTZ,                                  -- diisi admin saat membekukan akun
  created_at       TIMESTAMPTZ  NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX IF NOT EXISTS idx_users_username_unique ON users (LOWER(username));
CREATE INDEX IF NOT EXISTS idx_users_role ON users (role);

-- 1.2 Kategori (Konser & Festival, Bioskop, Olahraga, Voucher, Lainnya)
CREATE TABLE IF NOT EXISTS categories (
  id      SERIAL PRIMARY KEY,
  slug    VARCHAR(30) NOT NULL UNIQUE,
  nama    VARCHAR(60) NOT NULL,
  ikon    VARCHAR(40) NOT NULL,
  urutan  INT         NOT NULL
);

-- 1.3 Venue / Lokasi Acara (dilengkapi koordinat GPS untuk kalkulasi jarak Haversine)
CREATE TABLE IF NOT EXISTS venues (
  id        SERIAL PRIMARY KEY,
  nama      VARCHAR(120) NOT NULL,
  kota      VARCHAR(60)  NOT NULL,
  alamat    TEXT,
  lat       DOUBLE PRECISION,
  lng       DOUBLE PRECISION
);
CREATE INDEX IF NOT EXISTS idx_venues_kota ON venues (kota);
CREATE INDEX IF NOT EXISTS idx_venues_nama_trgm ON venues USING gin (nama gin_trgm_ops);

-- 1.4 Katalog Induk Event & Template Voucher
CREATE TABLE IF NOT EXISTS events (
  id           SERIAL PRIMARY KEY,
  category_id  INT          NOT NULL REFERENCES categories(id),
  nama         VARCHAR(120) NOT NULL,
  nama_normal  VARCHAR(120) NOT NULL,                            -- lower(trim(nama))
  poster_url   TEXT,                                             -- path relatif /uploads/... atau URL
  venue_id     INT          REFERENCES venues(id),               -- opsional (mis. bioskop, voucher)
  tanggal      TIMESTAMPTZ,                                      -- opsional (mis. film, voucher)
  tanggal_opsi DATE[],                                           -- dukungan event multi-hari
  created_by   INT          NOT NULL REFERENCES users(id),
  created_at   TIMESTAMPTZ  NOT NULL DEFAULT now(),
  hidden       BOOLEAN      NOT NULL DEFAULT false
);
CREATE INDEX IF NOT EXISTS idx_events_category ON events (category_id);
CREATE INDEX IF NOT EXISTS idx_events_nama_trgm ON events USING gin (nama_normal gin_trgm_ops);

-- 1.5 Listing Penjualan Tiket / Voucher
CREATE TABLE IF NOT EXISTS listings (
  id                  SERIAL PRIMARY KEY,
  event_id            INT NOT NULL REFERENCES events(id),
  seller_id           INT NOT NULL REFERENCES users(id),

  venue_id            INT REFERENCES venues(id),
  venue_teks          VARCHAR(120),                              -- venue manual / "Online / Nasional" (voucher)
  kota                VARCHAR(60) NOT NULL,
  waktu_acara         TIMESTAMPTZ NOT NULL,                      -- jadwal acara / masa berlaku voucher

  jenis               VARCHAR(12) NOT NULL CHECK (jenis IN ('limited', 'last_minute')),
  tipe                VARCHAR(8)  NOT NULL CHECK (tipe IN ('digital', 'fisik')),
  seksi               VARCHAR(60),                               -- kategori kursi / nominal & varian voucher
  no_kursi            VARCHAR(60),

  harga               INT NOT NULL CHECK (harga > 0),
  harga_asli          INT CHECK (harga_asli > 0),
  jumlah_total        INT NOT NULL CHECK (jumlah_total >= 1),
  jumlah_terjual      INT NOT NULL DEFAULT 0 CHECK (jumlah_terjual >= 0),
  satuan              BOOLEAN NOT NULL DEFAULT true,

  terikat_nama        VARCHAR(10) NOT NULL CHECK (terikat_nama IN ('ya', 'tidak', 'tidak_tahu')),
  serah_terima        TEXT[] NOT NULL,                           -- transfer_eticket | cod | ekspedisi

  lokasi_penjual_kota VARCHAR(60),                               -- wajib jika tipe = 'fisik'
  lokasi_penjual_lat  DOUBLE PRECISION,
  lokasi_penjual_lng  DOUBLE PRECISION,

  ref_lat             DOUBLE PRECISION,                          -- titik acuan jarak (BR-7)
  ref_lng             DOUBLE PRECISION,

  catatan             TEXT,
  izinkan_wa          BOOLEAN NOT NULL DEFAULT false,
  hidden              BOOLEAN NOT NULL DEFAULT false,

  deleted_at          TIMESTAMPTZ,
  created_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
  confirmed_at        TIMESTAMPTZ NOT NULL DEFAULT now(),

  CHECK (jumlah_terjual <= jumlah_total),
  CHECK (venue_id IS NOT NULL OR venue_teks IS NOT NULL)
);
CREATE INDEX IF NOT EXISTS idx_listings_event   ON listings (event_id);
CREATE INDEX IF NOT EXISTS idx_listings_seller  ON listings (seller_id);
CREATE INDEX IF NOT EXISTS idx_listings_waktu   ON listings (waktu_acara);
CREATE INDEX IF NOT EXISTS idx_listings_kota    ON listings (kota);
CREATE INDEX IF NOT EXISTS idx_listings_created ON listings (created_at DESC);

-- 1.6 Foto Bukti Tiket per Listing (1–3 foto)
CREATE TABLE IF NOT EXISTS listing_photos (
  id         SERIAL PRIMARY KEY,
  listing_id INT  NOT NULL REFERENCES listings(id) ON DELETE CASCADE,
  url        TEXT NOT NULL,
  urutan     INT  NOT NULL DEFAULT 0
);

-- 1.7 Daftar Favorit / Saved
CREATE TABLE IF NOT EXISTS favorites (
  user_id    INT NOT NULL REFERENCES users(id)    ON DELETE CASCADE,
  listing_id INT NOT NULL REFERENCES listings(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, listing_id)
);

-- 1.8 Percakapan Chat Real-Time (Socket.IO)
CREATE TABLE IF NOT EXISTS conversations (
  id                   SERIAL PRIMARY KEY,
  listing_id           INT NOT NULL REFERENCES listings(id),
  buyer_id             INT NOT NULL REFERENCES users(id),
  seller_id            INT NOT NULL REFERENCES users(id),
  created_at           TIMESTAMPTZ NOT NULL DEFAULT now(),
  last_message_at      TIMESTAMPTZ,
  last_message_preview VARCHAR(80),
  buyer_last_read_at   TIMESTAMPTZ,
  seller_last_read_at  TIMESTAMPTZ,
  UNIQUE (listing_id, buyer_id),
  CHECK (buyer_id <> seller_id)
);
CREATE INDEX IF NOT EXISTS idx_conv_buyer  ON conversations (buyer_id,  last_message_at DESC);
CREATE INDEX IF NOT EXISTS idx_conv_seller ON conversations (seller_id, last_message_at DESC);

-- 1.9 Pesan Chat
CREATE TABLE IF NOT EXISTS messages (
  id              BIGSERIAL PRIMARY KEY,
  conversation_id INT NOT NULL REFERENCES conversations(id) ON DELETE CASCADE,
  sender_id       INT NOT NULL REFERENCES users(id),
  isi             TEXT NOT NULL CHECK (char_length(isi) BETWEEN 1 AND 1000),
  created_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_messages_conv ON messages (conversation_id, id DESC);

-- 1.10 Pemblokiran Pengguna
CREATE TABLE IF NOT EXISTS blocks (
  blocker_id INT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  blocked_id INT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (blocker_id, blocked_id),
  CHECK (blocker_id <> blocked_id)
);

-- 1.11 Laporan Moderasi (Listing, Event, Pengguna)
CREATE TABLE IF NOT EXISTS reports (
  id          SERIAL PRIMARY KEY,
  reporter_id INT NOT NULL REFERENCES users(id),
  target_type VARCHAR(10) NOT NULL CHECK (target_type IN ('listing', 'event', 'user')),
  target_id   INT NOT NULL,
  alasan      VARCHAR(20) NOT NULL CHECK (alasan IN ('penipuan', 'tiket_palsu', 'spam', 'tidak_pantas', 'lainnya')),
  keterangan  TEXT,
  status      VARCHAR(10) NOT NULL DEFAULT 'baru' CHECK (status IN ('baru', 'ditinjau', 'selesai')),
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_reports_status ON reports (status, created_at);

-- 1.12 Banner Carousel Home (dikelola dari Dashboard Admin /admin)
CREATE TABLE IF NOT EXISTS banners (
  id              SERIAL PRIMARY KEY,
  type            VARCHAR(30)  NOT NULL DEFAULT 'standard',
  badge           VARCHAR(50),
  title           VARCHAR(150) NOT NULL,
  subtitle        TEXT,
  cta_label       VARCHAR(50),
  target_type     VARCHAR(50)  NOT NULL,
  target_payload  VARCHAR(100),
  image_url       TEXT,
  gradient_colors TEXT[],
  urutan          INT          NOT NULL DEFAULT 0,
  is_active       BOOLEAN      NOT NULL DEFAULT true,
  created_at      TIMESTAMPTZ  NOT NULL DEFAULT now(),
  updated_at      TIMESTAMPTZ  NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_banners_active_urutan ON banners (is_active, urutan ASC);

-- 1.13 Pantau Tiket (Event Alerts)
CREATE TABLE IF NOT EXISTS event_alerts (
  id         SERIAL PRIMARY KEY,
  event_id   INT     NOT NULL REFERENCES events(id) ON DELETE CASCADE,
  user_id    INT     NOT NULL REFERENCES users(id)  ON DELETE CASCADE,
  is_active  BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT uq_event_user_alert UNIQUE (event_id, user_id)
);
CREATE INDEX IF NOT EXISTS idx_event_alerts_event ON event_alerts (event_id, is_active);
CREATE INDEX IF NOT EXISTS idx_event_alerts_user  ON event_alerts (user_id, is_active);

-- 1.14 Notifikasi In-App
CREATE TABLE IF NOT EXISTS notifications (
  id         SERIAL PRIMARY KEY,
  user_id    INT          NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  type       VARCHAR(30)  NOT NULL DEFAULT 'new_ticket',
  title      VARCHAR(160) NOT NULL,
  body       TEXT         NOT NULL,
  event_id   INT          REFERENCES events(id)   ON DELETE CASCADE,
  listing_id INT          REFERENCES listings(id) ON DELETE SET NULL,
  is_read    BOOLEAN      NOT NULL DEFAULT false,
  created_at TIMESTAMPTZ  NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_notifications_user_created ON notifications (user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_notifications_user_unread  ON notifications (user_id, is_read) WHERE is_read = false;

-- =============================================================================
-- 2. DATA AWAL (SEED) — KATEGORI, AKUN DEMO/ADMIN, VENUE, BANNER, EVENT & VOUCHER
-- =============================================================================

-- 2.1 Kategori (5 kategori utama)
INSERT INTO categories (slug, nama, ikon, urutan) VALUES
  ('konser-festival', 'Konser & Festival', 'music_note',    1),
  ('bioskop',         'Bioskop',           'movie',         2),
  ('olahraga',        'Olahraga',          'sports_soccer', 3),
  ('voucher',         'Voucher',           'local_offer',   4),
  ('hiburan-lain',    'Lainnya',           'more_horiz',    5)
ON CONFLICT (slug) DO UPDATE
  SET nama = EXCLUDED.nama,
      ikon = EXCLUDED.ikon,
      urutan = EXCLUDED.urutan;

-- 2.2 Akun Admin & Akun Contoh
-- Admin: admin@droptix.id / AdminDroptix123!
-- User contoh: raka@droptix.dev, dina@droptix.dev, bagas@droptix.dev / AdminDroptix123!
INSERT INTO users (username, nama, email, password_hash, no_wa, kota, role) VALUES
  ('admin',         'Admin Droptix', 'admin@droptix.id',  '$2b$10$gMnv3a3yGVyL9sbG1Qrnx..Hz1yUjAsi6tInivzl2M7JRfuqOMgSm', '6281234567800', 'Surabaya', 'admin'),
  ('raka_pratama',  'Raka Pratama',  'raka@droptix.dev',  '$2b$10$gMnv3a3yGVyL9sbG1Qrnx..Hz1yUjAsi6tInivzl2M7JRfuqOMgSm', '6281234567801', 'Surabaya', 'user'),
  ('dina_larasati', 'Dina Larasati', 'dina@droptix.dev',  '$2b$10$gMnv3a3yGVyL9sbG1Qrnx..Hz1yUjAsi6tInivzl2M7JRfuqOMgSm', '6281234567802', 'Surabaya', 'user'),
  ('bagas_wijaya',  'Bagas Wijaya',  'bagas@droptix.dev', '$2b$10$gMnv3a3yGVyL9sbG1Qrnx..Hz1yUjAsi6tInivzl2M7JRfuqOMgSm', '6281234567803', 'Jakarta',  'user')
ON CONFLICT (email) DO NOTHING;

-- 2.3 Venue Utama di Kota-Kota Besar Indonesia
INSERT INTO venues (nama, kota, alamat, lat, lng)
SELECT v.nama, v.kota, v.alamat, v.lat, v.lng
FROM (VALUES
  ('Tunjungan Plaza 5 (XXI)',                 'Surabaya',   'Jl. Basuki Rahmat No.8-12, Surabaya',             -7.26278, 112.73917),
  ('Grand City Convention Hall',              'Surabaya',   'Jl. Kusuma Bangsa No.1, Surabaya',                -7.26150, 112.74850),
  ('Pakuwon Mall (XXI)',                      'Surabaya',   'Jl. Mayjend. Jonosewojo No.2, Surabaya',          -7.28950, 112.67510),
  ('Stadion Gelora Bung Tomo',                'Surabaya',   'Benowo, Surabaya',                                -7.22320, 112.62280),
  ('DBL Arena Surabaya',                      'Surabaya',   'Jl. Ahmad Yani No.88, Surabaya',                  -7.32050, 112.73220),
  ('Graha Unesa',                             'Surabaya',   'Lidah Wetan, Lakarsantri, Surabaya',              -7.30050, 112.67310),
  ('Stadion Utama Gelora Bung Karno',         'Jakarta',    'Jl. Pintu Satu Senayan, Jakarta Pusat',           -6.21858, 106.80261),
  ('Jakarta Convention Center (JCC)',         'Jakarta',    'Jl. Gatot Subroto, Senayan, Jakarta Pusat',       -6.21444, 106.80750),
  ('Grand Indonesia (CGV)',                   'Jakarta',    'Jl. M.H. Thamrin No.1, Jakarta Pusat',            -6.19630, 106.82230),
  ('ICE BSD',                                 'Tangerang',  'Jl. BSD Grand Boulevard Raya No.1, Tangerang',    -6.30026, 106.63660),
  ('Trans Studio Bandung',                    'Bandung',    'Jl. Gatot Subroto No.289, Bandung',               -6.92619, 107.63622),
  ('Stadion Gelora Bandung Lautan Api (GBLA)','Bandung',    'Rancabolang, Gedebage, Bandung',                  -6.95720, 107.71210),
  ('Jogja Expo Center (JEC)',                 'Yogyakarta', 'Jl. Raya Janti No.108, Bantul, Yogyakarta',       -7.79890, 110.40790),
  ('Garuda Wisnu Kencana (GWK)',              'Bali',       'Jl. Raya Uluwatu, Ungasan, Badung, Bali',         -8.81050, 115.16680),
  ('Centre Point Mall (XXI)',                 'Medan',      'Jl. Jawa No.8, Medan Timur, Medan',                3.59190,  98.68260),
  ('Celebes Convention Center (CCC)',         'Makassar',   'Jl. Metro Tanjung Bunga, Mariso, Makassar',       -5.15580, 119.40720)
) AS v(nama, kota, alamat, lat, lng)
WHERE NOT EXISTS (
  SELECT 1 FROM venues existing WHERE existing.nama = v.nama AND existing.kota = v.kota
);

-- 2.4 Banner Carousel Home (2 baris minimalis, tersinkron dengan Dashboard Admin /admin)
INSERT INTO banners (type, title, subtitle, target_type, target_payload, image_url, urutan, is_active)
SELECT b.type, b.title, b.subtitle, b.target_type, b.target_payload, b.image_url, b.urutan, b.is_active
FROM (VALUES
  ('promo', 'Tiket Konser Resell', 'Cari tiket sold-out tangan kedua', 'search_category', 'konser-festival', 'https://images.unsplash.com/photo-1540039155733-5bb30b53aa14?auto=format&fit=crop&w=1200&q=80', 1, true),
  ('promo', 'Tiket Last-Minute',   'Harga turun menjelang acara',      'search_jenis',    'last_minute',     'https://images.unsplash.com/photo-1459749411175-04bf5292ceea?auto=format&fit=crop&w=1200&q=80', 2, true),
  ('promo', 'Jual Tiket Nganggur', 'Posting cepat, chat langsung',     'sell',            NULL,              'https://images.unsplash.com/photo-1492684223066-81342ee5ff30?auto=format&fit=crop&w=1200&q=80', 3, true),
  ('promo', 'Pantau Tiket Langka', 'Notifikasi instan saat tersedia',  'search_jenis',    'limited',         'https://images.unsplash.com/photo-1501281668745-f7f57925c3b4?auto=format&fit=crop&w=1200&q=80', 4, true)
) AS b(type, title, subtitle, target_type, target_payload, image_url, urutan, is_active)
WHERE NOT EXISTS (SELECT 1 FROM banners);

-- 2.5 Katalog Event Contoh & Template Induk Voucher
WITH admin_u AS (
  SELECT id FROM users WHERE role = 'admin' ORDER BY id ASC LIMIT 1
)
INSERT INTO events (category_id, nama, nama_normal, poster_url, venue_id, tanggal, created_by)
SELECT
  c.id,
  ev.nama,
  ev.nama_normal,
  ev.poster_url,
  v.id,
  ev.tanggal,
  admin_u.id
FROM (VALUES
  ('konser-festival', 'Nada Senja Live in Surabaya',  'nada senja live in surabaya',  'https://images.unsplash.com/photo-1540039155733-5bb30b53aa14?auto=format&fit=crop&w=600&q=80', 'Grand City Convention Hall',       now() + interval '5 hours'),
  ('bioskop',         'Avengers Doomsday',            'avengers doomsday',            'https://images.unsplash.com/photo-1517604931442-7e0c8ed2963c?auto=format&fit=crop&w=600&q=80', NULL,                               NULL),
  ('olahraga',        'Persebaya vs Persik Kediri',   'persebaya vs persik kediri',   'https://images.unsplash.com/photo-1574629810360-7efbbe195018?auto=format&fit=crop&w=600&q=80', 'Stadion Gelora Bung Tomo',         now() + interval '3 days'),
  ('voucher',         'Voucher Steam Gift Card',      'voucher steam gift card',      'https://images.unsplash.com/photo-1542751371-adc38448a05e?auto=format&fit=crop&w=600&q=80', NULL,                               NULL),
  ('voucher',         'Voucher Hotel & Staycation',   'voucher hotel staycation',     'https://images.unsplash.com/photo-1566073771259-6a8506099945?auto=format&fit=crop&w=600&q=80', NULL,                               NULL),
  ('voucher',         'Voucher MAP & Belanja',        'voucher map belanja',          'https://images.unsplash.com/photo-1607082348824-0a96f2a4b9da?auto=format&fit=crop&w=600&q=80', NULL,                               NULL),
  ('voucher',         'Voucher F&B & Restoran',       'voucher fb restoran',          'https://images.unsplash.com/photo-1517248135467-4c7edcad34c4?auto=format&fit=crop&w=600&q=80', NULL,                               NULL),
  ('voucher',         'Voucher Wisata & Wahana',      'voucher wisata wahana',        'https://images.unsplash.com/photo-1513889961551-628c1e5e2ee9?auto=format&fit=crop&w=600&q=80', NULL,                               NULL)
) AS ev(cat_slug, nama, nama_normal, poster_url, venue_nama, tanggal)
JOIN categories c ON c.slug = ev.cat_slug
LEFT JOIN venues v ON v.nama = ev.venue_nama
CROSS JOIN admin_u
WHERE NOT EXISTS (
  SELECT 1 FROM events existing WHERE existing.nama_normal = ev.nama_normal
);

-- 2.6 Contoh Listing Aktif (Limited, Last-Minute, dan Voucher)
INSERT INTO listings (
  event_id, seller_id, venue_id, venue_teks, kota, waktu_acara,
  jenis, tipe, seksi, harga, harga_asli, jumlah_total, satuan,
  terikat_nama, serah_terima, ref_lat, ref_lng, catatan, izinkan_wa
)
SELECT
  e.id, u.id, v.id, NULL, 'Surabaya', now() + interval '5 hours',
  'last_minute', 'digital', 'Festival A', 225000, 350000, 2, true,
  'tidak', ARRAY['transfer_eticket'], v.lat, v.lng,
  'Berhalangan hadir mendadak, siap transfer e-ticket.', true
FROM events e
JOIN users u ON u.email = 'raka@droptix.dev'
JOIN venues v ON v.nama = 'Grand City Convention Hall'
WHERE e.nama_normal = 'nada senja live in surabaya'
  AND NOT EXISTS (SELECT 1 FROM listings WHERE event_id = e.id AND seller_id = u.id);

INSERT INTO listings (
  event_id, seller_id, venue_id, venue_teks, kota, waktu_acara,
  jenis, tipe, seksi, harga, harga_asli, jumlah_total, satuan,
  terikat_nama, serah_terima, ref_lat, ref_lng, catatan, izinkan_wa
)
SELECT
  e.id, u.id, v.id, NULL, 'Surabaya', now() + interval '2 days',
  'limited', 'digital', 'Studio 1 · Kursi E15', 35000, 50000, 3, true,
  'tidak', ARRAY['transfer_eticket'], v.lat, v.lng,
  'Kursi tengah strategis, transfer via M-Tix.', false
FROM events e
JOIN users u ON u.email = 'dina@droptix.dev'
JOIN venues v ON v.nama = 'Tunjungan Plaza 5 (XXI)'
WHERE e.nama_normal = 'avengers doomsday'
  AND NOT EXISTS (SELECT 1 FROM listings WHERE event_id = e.id AND seller_id = u.id);

INSERT INTO listings (
  event_id, seller_id, venue_id, venue_teks, kota, waktu_acara,
  jenis, tipe, seksi, harga, harga_asli, jumlah_total, satuan,
  terikat_nama, serah_terima, ref_lat, ref_lng, catatan, izinkan_wa
)
SELECT
  e.id, u.id, NULL, 'Online / Nasional', 'Nasional', now() + interval '30 days',
  'limited', 'digital', 'Nominal Rp 120.000', 105000, 120000, 4, true,
  'tidak', ARRAY['transfer_eticket'], NULL, NULL,
  'Kode redeem resmi Steam Wallet IDR, dikirim via chat.', true
FROM events e
JOIN users u ON u.email = 'bagas@droptix.dev'
WHERE e.nama_normal = 'voucher steam gift card'
  AND NOT EXISTS (SELECT 1 FROM listings WHERE event_id = e.id AND seller_id = u.id);

COMMIT;
