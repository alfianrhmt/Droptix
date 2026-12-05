'use strict';

const express = require('express');
const { z } = require('zod');
const { requireAdmin } = require('../middleware/auth');
const { validate } = require('../middleware/validate');
const { Errors } = require('../utils/errors');

const updateReportSchema = z.object({
  status: z.enum(['baru', 'ditinjau', 'selesai']).optional(),
  action: z.enum(['none', 'hide_target', 'ban_user']).optional(),
});

const createBannerSchema = z.object({
  type: z.enum(['standard', 'hype_triptych']).default('standard'),
  title: z.string().trim().min(2, 'Judul banner minimal 2 karakter.').max(150),
  badge: z.string().trim().max(50).optional().nullable(),
  subtitle: z.string().trim().max(300).optional().nullable(),
  cta_label: z.string().trim().max(50).optional().nullable(),
  target_type: z
    .enum(['category', 'search', 'sell', 'filter', 'event'])
    .default('search'),
  target_payload: z.string().trim().max(100).optional().nullable(),
  image_url: z.string().trim().optional().nullable(),
  urutan: z.coerce.number().int().min(0).default(1),
  is_active: z.boolean().default(true),
});

const updateBannerSchema = createBannerSchema.partial();

const toggleHiddenSchema = z.object({
  hidden: z.boolean(),
});

const toggleBanSchema = z.object({
  banned: z.boolean(),
});

function createAdminRouter(db, requireAuth) {
  const router = express.Router();

  // Semua endpoint admin wajib login JWT + role === 'admin'
  router.use(requireAuth, requireAdmin);

  // -------------------------------------------------------------------------
  // 1. OVERVIEW / STATISTIK
  // -------------------------------------------------------------------------
  router.get('/overview', async (_req, res, next) => {
    try {
      const [statsRes, recentReportsRes, recentListingsRes] = await Promise.all([
        db.query(`
          SELECT
            (SELECT COUNT(*)::int FROM users) AS users_total,
            (SELECT COUNT(*)::int FROM users WHERE banned_at IS NOT NULL) AS users_banned,
            (SELECT COUNT(*)::int FROM listings WHERE deleted_at IS NULL AND hidden = false AND (jumlah_total - jumlah_terjual) > 0 AND waktu_acara > now()) AS listings_active,
            (SELECT COUNT(*)::int FROM listings WHERE deleted_at IS NULL AND hidden = true) AS listings_hidden,
            (SELECT COUNT(*)::int FROM listings WHERE deleted_at IS NULL) AS listings_total,
            (SELECT COUNT(*)::int FROM events) AS events_total,
            (SELECT COUNT(*)::int FROM events WHERE hidden = true) AS events_hidden,
            (SELECT COUNT(*)::int FROM reports WHERE status = 'baru') AS reports_new,
            (SELECT COUNT(*)::int FROM reports) AS reports_total,
            (SELECT COUNT(*)::int FROM banners WHERE is_active = true) AS banners_active
        `),
        db.query(`
          SELECT r.id, r.target_type, r.target_id, r.alasan, r.keterangan, r.status, r.created_at,
                 u.nama AS reporter_nama, u.email AS reporter_email
          FROM reports r
          JOIN users u ON u.id = r.reporter_id
          ORDER BY r.created_at DESC
          LIMIT 5
        `),
        db.query(`
          SELECT l.id, l.harga, l.jumlah_total, l.jumlah_terjual, l.jenis, l.kota, l.hidden, l.created_at,
                 e.nama AS event_nama, u.nama AS seller_nama
          FROM listings l
          JOIN events e ON e.id = l.event_id
          JOIN users u ON u.id = l.seller_id
          WHERE l.deleted_at IS NULL
          ORDER BY l.created_at DESC
          LIMIT 5
        `),
      ]);

      return res.json({
        data: {
          stats: statsRes.rows[0],
          recent_reports: recentReportsRes.rows,
          recent_listings: recentListingsRes.rows,
        },
      });
    } catch (err) {
      return next(err);
    }
  });

  // -------------------------------------------------------------------------
  // 2. MODERASI LAPORAN (REPORTS)
  // -------------------------------------------------------------------------
  router.get('/reports', async (req, res, next) => {
    try {
      const status = (req.query.status || 'all').toString();
      const params = [];
      let where = '';
      if (['baru', 'ditinjau', 'selesai'].includes(status)) {
        params.push(status);
        where = 'WHERE r.status = $1';
      }

      const { rows } = await db.query(
        `SELECT
           r.id, r.target_type, r.target_id, r.alasan, r.keterangan, r.status, r.created_at,
           rep.nama AS reporter_nama, rep.email AS reporter_email,
           CASE
             WHEN r.target_type = 'listing' THEN (
               SELECT e.nama || ' (Rp ' || l.harga || ')'
               FROM listings l JOIN events e ON e.id = l.event_id
               WHERE l.id = r.target_id
             )
             WHEN r.target_type = 'event' THEN (
               SELECT e.nama FROM events e WHERE e.id = r.target_id
             )
             WHEN r.target_type = 'user' THEN (
               SELECT u.nama || ' (' || u.email || ')' FROM users u WHERE u.id = r.target_id
             )
             ELSE NULL
           END AS target_label,
           CASE
             WHEN r.target_type = 'listing' THEN (SELECT l.hidden FROM listings l WHERE l.id = r.target_id)
             WHEN r.target_type = 'event' THEN (SELECT e.hidden FROM events e WHERE e.id = r.target_id)
             WHEN r.target_type = 'user' THEN (SELECT u.banned_at IS NOT NULL FROM users u WHERE u.id = r.target_id)
             ELSE false
           END AS target_moderated
         FROM reports r
         JOIN users rep ON rep.id = r.reporter_id
         ${where}
         ORDER BY
           CASE r.status WHEN 'baru' THEN 0 WHEN 'ditinjau' THEN 1 ELSE 2 END,
           r.created_at DESC
         LIMIT 100`,
        params
      );

      return res.json({ data: rows });
    } catch (err) {
      return next(err);
    }
  });

  router.patch(
    '/reports/:id',
    validate(updateReportSchema),
    async (req, res, next) => {
      try {
        const reportId = Number(req.params.id);
        if (!Number.isInteger(reportId) || reportId <= 0) {
          return next(Errors.validation('ID laporan tidak valid.'));
        }

        const existingRes = await db.query(
          'SELECT * FROM reports WHERE id = $1 LIMIT 1',
          [reportId]
        );
        if (existingRes.rows.length === 0) {
          return next(Errors.notFound('Laporan tidak ditemukan.'));
        }
        const report = existingRes.rows[0];

        const { status, action } = req.body;
        let nextStatus = status || report.status;

        if (action === 'hide_target') {
          if (report.target_type === 'listing') {
            await db.query('UPDATE listings SET hidden = true WHERE id = $1', [
              report.target_id,
            ]);
          } else if (report.target_type === 'event') {
            await db.query('UPDATE events SET hidden = true WHERE id = $1', [
              report.target_id,
            ]);
          }
          if (!status) nextStatus = 'selesai';
        } else if (action === 'ban_user') {
          let userIdToBan = null;
          if (report.target_type === 'user') {
            userIdToBan = report.target_id;
          } else if (report.target_type === 'listing') {
            const lRes = await db.query(
              'SELECT seller_id FROM listings WHERE id = $1',
              [report.target_id]
            );
            if (lRes.rows.length > 0) userIdToBan = lRes.rows[0].seller_id;
          }
          if (userIdToBan && Number(userIdToBan) !== Number(req.user.id)) {
            await db.query(
              'UPDATE users SET banned_at = now() WHERE id = $1 AND role <> $2',
              [userIdToBan, 'admin']
            );
          }
          if (!status) nextStatus = 'selesai';
        }

        const { rows } = await db.query(
          'UPDATE reports SET status = $1 WHERE id = $2 RETURNING *',
          [nextStatus, reportId]
        );

        return res.json({ data: rows[0] });
      } catch (err) {
        return next(err);
      }
    }
  );

  // -------------------------------------------------------------------------
  // 3. KELOLA BANNER HOME (BANNERS CRUD)
  // -------------------------------------------------------------------------
  router.get('/banners', async (_req, res, next) => {
    try {
      const { rows } = await db.query(
        `SELECT id, type, badge, title, subtitle, cta_label, target_type, target_payload, image_url, urutan, is_active, created_at, updated_at
         FROM banners
         ORDER BY urutan ASC, id ASC`
      );
      return res.json({ data: rows });
    } catch (err) {
      return next(err);
    }
  });

  router.post(
    '/banners',
    validate(createBannerSchema),
    async (req, res, next) => {
      try {
        const b = req.body;
        const { rows } = await db.query(
          `INSERT INTO banners (type, badge, title, subtitle, cta_label, target_type, target_payload, image_url, urutan, is_active)
           VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)
           RETURNING *`,
          [
            b.type,
            b.badge || null,
            b.title,
            b.subtitle || null,
            b.cta_label || null,
            b.target_type,
            b.target_payload || null,
            b.image_url || null,
            b.urutan,
            b.is_active,
          ]
        );
        return res.status(201).json({ data: rows[0] });
      } catch (err) {
        return next(err);
      }
    }
  );

  router.patch(
    '/banners/:id',
    validate(updateBannerSchema),
    async (req, res, next) => {
      try {
        const bannerId = Number(req.params.id);
        if (!Number.isInteger(bannerId) || bannerId <= 0) {
          return next(Errors.validation('ID banner tidak valid.'));
        }

        const fields = [
          'type',
          'badge',
          'title',
          'subtitle',
          'cta_label',
          'target_type',
          'target_payload',
          'image_url',
          'urutan',
          'is_active',
        ];
        const sets = [];
        const values = [];
        let idx = 1;

        for (const field of fields) {
          if (req.body[field] !== undefined) {
            sets.push(`${field} = $${idx++}`);
            values.push(req.body[field]);
          }
        }
        if (sets.length === 0) {
          return next(Errors.validation('Tidak ada perubahan yang dikirim.'));
        }
        sets.push('updated_at = now()');
        values.push(bannerId);

        const { rows } = await db.query(
          `UPDATE banners SET ${sets.join(', ')} WHERE id = $${idx} RETURNING *`,
          values
        );
        if (rows.length === 0) {
          return next(Errors.notFound('Banner tidak ditemukan.'));
        }
        return res.json({ data: rows[0] });
      } catch (err) {
        return next(err);
      }
    }
  );

  router.delete('/banners/:id', async (req, res, next) => {
    try {
      const bannerId = Number(req.params.id);
      if (!Number.isInteger(bannerId) || bannerId <= 0) {
        return next(Errors.validation('ID banner tidak valid.'));
      }
      const { rowCount } = await db.query('DELETE FROM banners WHERE id = $1', [
        bannerId,
      ]);
      if (rowCount === 0) {
        return next(Errors.notFound('Banner tidak ditemukan.'));
      }
      return res.json({ data: { deleted: true, id: bannerId } });
    } catch (err) {
      return next(err);
    }
  });

  // -------------------------------------------------------------------------
  // 4. KELOLA LISTING
  // -------------------------------------------------------------------------
  router.get('/listings', async (req, res, next) => {
    try {
      const q = (req.query.q || '').toString().trim();
      const status = (req.query.status || 'all').toString();
      const conds = ['l.deleted_at IS NULL'];
      const params = [];

      if (q) {
        params.push(`%${q}%`);
        conds.push(
          `(e.nama ILIKE $${params.length} OR u.nama ILIKE $${params.length} OR l.kota ILIKE $${params.length})`
        );
      }
      if (status === 'hidden') {
        conds.push('l.hidden = true');
      } else if (status === 'active') {
        conds.push('l.hidden = false');
      }

      const { rows } = await db.query(
        `SELECT l.id, l.harga, l.jumlah_total, l.jumlah_terjual, l.jenis, l.tipe, l.kota,
                l.waktu_acara, l.hidden, l.created_at,
                e.id AS event_id, e.nama AS event_nama,
                u.id AS seller_id, u.nama AS seller_nama, u.email AS seller_email
         FROM listings l
         JOIN events e ON e.id = l.event_id
         JOIN users u ON u.id = l.seller_id
         WHERE ${conds.join(' AND ')}
         ORDER BY l.created_at DESC
         LIMIT 100`,
        params
      );
      return res.json({ data: rows });
    } catch (err) {
      return next(err);
    }
  });

  router.patch(
    '/listings/:id',
    validate(toggleHiddenSchema),
    async (req, res, next) => {
      try {
        const id = Number(req.params.id);
        const { rows } = await db.query(
          'UPDATE listings SET hidden = $1, updated_at = now() WHERE id = $2 AND deleted_at IS NULL RETURNING id, hidden',
          [req.body.hidden, id]
        );
        if (rows.length === 0) {
          return next(Errors.notFound('Listing tidak ditemukan.'));
        }
        return res.json({ data: rows[0] });
      } catch (err) {
        return next(err);
      }
    }
  );

  router.delete('/listings/:id', async (req, res, next) => {
    try {
      const id = Number(req.params.id);
      const { rowCount } = await db.query(
        'UPDATE listings SET deleted_at = now() WHERE id = $1 AND deleted_at IS NULL',
        [id]
      );
      if (rowCount === 0) {
        return next(Errors.notFound('Listing tidak ditemukan.'));
      }
      return res.json({ data: { deleted: true, id } });
    } catch (err) {
      return next(err);
    }
  });

  // -------------------------------------------------------------------------
  // 5. KELOLA EVENT
  // -------------------------------------------------------------------------
  router.get('/events', async (req, res, next) => {
    try {
      const q = (req.query.q || '').toString().trim();
      const status = (req.query.status || 'all').toString();
      const conds = [];
      const params = [];

      if (q) {
        params.push(`%${q}%`);
        conds.push(`e.nama ILIKE $${params.length}`);
      }
      if (status === 'hidden') {
        conds.push('e.hidden = true');
      } else if (status === 'visible') {
        conds.push('e.hidden = false');
      }

      const where = conds.length ? `WHERE ${conds.join(' AND ')}` : '';
      const { rows } = await db.query(
        `SELECT e.id, e.nama, e.poster_url, e.tanggal, e.hidden, e.created_at,
                c.nama AS category_nama,
                v.nama AS venue_nama, v.kota AS venue_kota,
                COUNT(l.id) FILTER (WHERE l.deleted_at IS NULL AND l.hidden = false)::int AS listings_count
         FROM events e
         JOIN categories c ON c.id = e.category_id
         LEFT JOIN venues v ON v.id = e.venue_id
         LEFT JOIN listings l ON l.event_id = e.id
         ${where}
         GROUP BY e.id, c.nama, v.nama, v.kota
         ORDER BY e.created_at DESC
         LIMIT 100`,
        params
      );
      return res.json({ data: rows });
    } catch (err) {
      return next(err);
    }
  });

  router.patch(
    '/events/:id',
    validate(toggleHiddenSchema),
    async (req, res, next) => {
      try {
        const id = Number(req.params.id);
        const { rows } = await db.query(
          'UPDATE events SET hidden = $1 WHERE id = $2 RETURNING id, hidden',
          [req.body.hidden, id]
        );
        if (rows.length === 0) {
          return next(Errors.notFound('Event tidak ditemukan.'));
        }
        return res.json({ data: rows[0] });
      } catch (err) {
        return next(err);
      }
    }
  );

  // -------------------------------------------------------------------------
  // 6. KELOLA PENGGUNA (USERS)
  // -------------------------------------------------------------------------
  router.get('/users', async (req, res, next) => {
    try {
      const q = (req.query.q || '').toString().trim();
      const status = (req.query.status || 'all').toString();
      const conds = [];
      const params = [];

      if (q) {
        params.push(`%${q}%`);
        conds.push(
          `(u.nama ILIKE $${params.length} OR u.email ILIKE $${params.length} OR u.username ILIKE $${params.length})`
        );
      }
      if (status === 'banned') {
        conds.push('u.banned_at IS NOT NULL');
      } else if (status === 'active') {
        conds.push('u.banned_at IS NULL');
      }

      const where = conds.length ? `WHERE ${conds.join(' AND ')}` : '';
      const { rows } = await db.query(
        `SELECT u.id, u.username, u.nama, u.email, u.kota, u.role, u.banned_at, u.created_at,
                COUNT(l.id) FILTER (WHERE l.deleted_at IS NULL)::int AS listings_count
         FROM users u
         LEFT JOIN listings l ON l.seller_id = u.id
         ${where}
         GROUP BY u.id
         ORDER BY u.created_at DESC
         LIMIT 100`,
        params
      );
      return res.json({ data: rows });
    } catch (err) {
      return next(err);
    }
  });

  router.patch(
    '/users/:id/ban',
    validate(toggleBanSchema),
    async (req, res, next) => {
      try {
        const id = Number(req.params.id);
        if (Number(id) === Number(req.user.id)) {
          return next(
            Errors.validation('Tidak dapat membekukan akun admin sendiri.')
          );
        }
        const { rows } = await db.query(
          `UPDATE users
           SET banned_at = CASE WHEN $1::boolean THEN now() ELSE NULL END
           WHERE id = $2 AND role <> 'admin'
           RETURNING id, nama, email, role, banned_at`,
          [req.body.banned, id]
        );
        if (rows.length === 0) {
          return next(
            Errors.notFound(
              'Pengguna tidak ditemukan atau merupakan akun admin.'
            )
          );
        }
        return res.json({ data: rows[0] });
      } catch (err) {
        return next(err);
      }
    }
  );

  return router;
}

module.exports = { createAdminRouter };
