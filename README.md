# Droptix

Aplikasi **agregator tiket resell** (*Limited*, *Last-Minute*, dan *Voucher*) berbasis **mobile-first (Flutter)** dengan backend **Express.js + Socket.IO + PostgreSQL 16** serta **Dashboard Admin Web (`/admin`)**.

## Fitur Utama

- **Beranda & Eksplorasi Berbasis Lokasi**: Deteksi lokasi GPS / pilih kota manual, carousel banner editorial tersinkron dengan Dashboard Admin, pintasan **Limited** & **Last-Minute** (dengan timer hitung mundur *live*), 5 kategori (*Konser & Festival*, *Bioskop*, *Olahraga*, *Voucher*, *Lainnya*), dan bagian **Sedang Populer**.
- **Pencarian & Pemeringkatan Multi-Faktor**: Filter kata kunci, kategori, jenis resell, tipe tiket (digital/fisik), rentang harga, radius jarak (Haversine), dan pemeringkatan relevansi adaptif (*Last-Minute* memprioritaskan jarak & waktu, *Limited* memprioritaskan harga).
- **Detail Acara & Detail Tiket**: Agregasi penjual per acara, profil penjual berfoto avatar, statistik tiket, tombol **Pantau Tiket** (*event alerts* + notifikasi *in-app*), serta transparansi harga & bukti foto tiket dengan privasi kontak terjaga.
- **Alur Jual Tiket 5 Langkah & Adaptif Voucher**: Pemilihan katalog event/template voucher, input merchant/lokasi manual khusus kategori Voucher, pengaturan harga/stok/serah terima, unggah bukti tiket, pratinjau, serta pengelolaan stok & konfirmasi ketersediaan di tab **Penjualan**.
- **Chat Real-Time (Socket.IO)**: Percakapan langsung antara pembeli dan penjual lengkap dengan indikator belum dibaca, pelaporan konten (*moderation*), dan pemblokiran pengguna.
- **Dashboard Admin Web (`/admin`)**: Portal web berbasis RBAC (`role = 'admin'`) untuk statistik real-time, manajemen **Banner Home**, manajemen **Event**, **Listing**, **Pengguna (Ban/Unban)**, dan peninjauan **Laporan Moderasi**.

---

## Prasyarat

- [Docker](https://www.docker.com/) & Docker Compose
- [Flutter](https://flutter.dev/) ≥ 3.13
- Node.js ≥ 20 (untuk pengembangan backend tanpa Docker)

## Cara Cepat (Windows One-Click)

Cukup klik ganda berkas skrip di root folder proyek:
- **`start-droptix.bat`**: Otomatis mengecek Docker Desktop, menyalakan database PostgreSQL & API Express, dan menjalankan aplikasi Flutter.
- **`stop-droptix.bat`**: Menghentikan container database dan backend saat selesai digunakan.

---

## Menjalankan Backend & Database (Manual)

```bash
# 1. Salin dan isi variabel lingkungan
cp .env.example .env

# 2. Jalankan PostgreSQL 16 + Express API via Docker Compose
docker compose up -d

# 3. Jalankan migrasi dan seed awal
cd backend
npm run migrate
npm run seed

# 4. Cek health endpoint
curl http://localhost:3000/api/v1/health
```

### Script Database Tunggal (Siap Import)

Jika ingin mengimpor struktur seluruh 14 tabel beserta data awal secara langsung ke PostgreSQL / pgAdmin / DBeaver tanpa menjalankan migrasi satu per satu, gunakan berkas SQL tunggal di:
- **[`docs/droptix_database.sql`](docs/droptix_database.sql)**

```bash
psql -U postgres -d droptix -f docs/droptix_database.sql
```

---

## Menjalankan Frontend Flutter

```bash
cd app
flutter pub get

# Jalankan di Chrome / Mobile Emulator
flutter run

# Atau bangun versi Web produksi
flutter build web --no-pub
```

---

## Dashboard Admin Web (`/admin`)

Setelah backend berjalan pada port `3000`, Dashboard Admin dapat diakses melalui browser di:
- **URL:** `http://localhost:3000/admin/`
- **Akun Admin Bawaan:**
  - **Email:** `admin@droptix.id`
  - **Password:** `AdminDroptix123!`

---

## Akun Contoh Pengguna (Pengembangan / Demo)

Password untuk akun pengguna hasil `npm run seed`: `Droptix123!` *(atau `AdminDroptix123!` jika diimpor langsung dari `docs/droptix_database.sql`)*.

| Nama | Username | Email | Kota | No. WhatsApp | Role |
|---|---|---|---|---|---|
| Admin Droptix | `admin` | `admin@droptix.id` | Surabaya | `6281234567800` | `admin` |
| Raka Pratama | `raka_pratama` | `raka@droptix.dev` | Surabaya | `6281234567801` | `user` |
| Dina Larasati | `dina_larasati` | `dina@droptix.dev` | Surabaya | `6281234567802` | `user` |
| Bagas Wijaya | `bagas_wijaya` | `bagas@droptix.dev` | Jakarta | `6281234567803` | `user` |

---

## Struktur Repositori

```text
Droptix/
├── app/                          # Frontend Flutter (Mobile & Web)
│   ├── lib/
│   │   ├── core/                 # Theme, widgets bersama, auth, location, network
│   │   └── features/             # Home, Search, EventDetail, ListingDetail, Sell, Chat, Saved, Profile
│   └── test/                     # Widget & unit tests Flutter
├── backend/                      # Backend Express.js + Socket.IO + PostgreSQL
│   ├── admin/                    # Dashboard Admin Web (/admin)
│   ├── db/
│   │   ├── migrations/           # 11 berkas migrasi SQL berurutan (001–011)
│   │   └── seed.js               # Seeder data awal idempoten
│   ├── src/                      # Routes, middleware RBAC/JWT, realtime Socket.IO
│   └── tests/                    # Pengujian unit & integrasi Jest
├── docs/                         # Dokumentasi proyek, artikel ilmiah & script SQL tunggal
│   ├── droptix_database.sql      # Script database lengkap siap import (DDL + Seed)
│   └── ...
├── docker-compose.yml            # Stack lokal (PostgreSQL 16 + Express API)
├── docker-compose.prod.yml       # Stack produksi (Caddy HTTPS + backup harian)
├── .env.example
└── README.md
```

---

## Deployment Produksi (HTTPS & Backup Terjadwal)

Droptix siap dideploy ke server publik (VPS/Cloud) menggunakan `docker-compose.prod.yml`:
1. **Caddy Reverse Proxy**: Sertifikat SSL/TLS otomatis (Let's Encrypt / HTTPS) untuk HTTP dan WebSocket.
2. **PostgreSQL 16**: Volume persisten `pgdata` dengan healthcheck otomatis.
3. **Penyimpanan Unggahan Persisten**: Foto tiket & poster pada volume `uploads_data`.
4. **Backup Terjadwal**: Kontainer backup menjalankan `pg_dump` otomatis setiap pukul 02:00 dengan retensi 7 hari.

```bash
cp .env.example .env
docker compose -f docker-compose.prod.yml up -d --build
docker compose -f docker-compose.prod.yml exec api npm run migrate
docker compose -f docker-compose.prod.yml exec api npm run seed
```

## Membangun APK Rilis Android

```bash
cd app
flutter build apk --release --dart-define=API_BASE_URL=https://api.droptix.app/api/v1
```

Berkas APK keluaran tersedia di `app/build/app/outputs/flutter-apk/app-release.apk`.

## Menjalankan Pengujian (Testing)

```bash
# Pengujian Backend (Jest — unit & integrasi API, RBAC admin, relevansi, Socket.IO)
cd backend
npm test

# Pengujian Frontend Flutter (unit & widget tests + static analysis)
cd app
flutter analyze --no-pub
flutter test --no-pub
```
