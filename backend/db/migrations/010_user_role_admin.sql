-- Migration 010: Tambah kolom role (RBAC user/admin) pada tabel users dan seed akun admin bawaan
ALTER TABLE users
  ADD COLUMN IF NOT EXISTS role VARCHAR(16) NOT NULL DEFAULT 'user';

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'users_role_check'
  ) THEN
    ALTER TABLE users
      ADD CONSTRAINT users_role_check CHECK (role IN ('user', 'admin'));
  END IF;
END $$;

CREATE INDEX IF NOT EXISTS idx_users_role ON users (role);

-- Akun admin bawaan untuk demo & moderasi:
-- Email: admin@droptix.id | Username: admin | Password: AdminDroptix123!
INSERT INTO users (username, nama, email, password_hash, kota, role, setuju_syarat_at)
VALUES (
  'admin',
  'Admin Droptix',
  'admin@droptix.id',
  '$2b$10$gMnv3a3yGVyL9sbG1Qrnx..Hz1yUjAsi6tInivzl2M7JRfuqOMgSm',
  'Surabaya',
  'admin',
  now()
)
ON CONFLICT (email) DO UPDATE SET role = 'admin';
