-- Seed template induk kategori Voucher (massal & generik untuk hotel/F&B/wisata)
-- Idempoten: hanya menambahkan jika belum ada event dengan nama_normal yang sama.

WITH voucher_cat AS (
  SELECT id FROM categories WHERE slug = 'voucher' LIMIT 1
),
admin_user AS (
  SELECT id FROM users ORDER BY CASE WHEN role = 'admin' THEN 0 ELSE 1 END, id ASC LIMIT 1
),
templates(nama, nama_normal, poster_url) AS (
  VALUES
    (
      'Voucher Hotel & Staycation',
      'voucher hotel staycation',
      'https://images.unsplash.com/photo-1566073771259-6a8506099945?auto=format&fit=crop&w=600&q=80'
    ),
    (
      'Voucher MAP & Belanja',
      'voucher map belanja',
      'https://images.unsplash.com/photo-1607082348824-0a96f2a4b9da?auto=format&fit=crop&w=600&q=80'
    ),
    (
      'Voucher F&B & Restoran',
      'voucher fb restoran',
      'https://images.unsplash.com/photo-1517248135467-4c7edcad34c4?auto=format&fit=crop&w=600&q=80'
    ),
    (
      'Voucher Wisata & Wahana',
      'voucher wisata wahana',
      'https://images.unsplash.com/photo-1513889961551-628c1e5e2ee9?auto=format&fit=crop&w=600&q=80'
    )
)
INSERT INTO events (category_id, nama, nama_normal, poster_url, created_by)
SELECT vc.id, t.nama, t.nama_normal, t.poster_url, au.id
FROM templates t
CROSS JOIN voucher_cat vc
CROSS JOIN admin_user au
WHERE NOT EXISTS (
  SELECT 1 FROM events e WHERE e.nama_normal = t.nama_normal
);
