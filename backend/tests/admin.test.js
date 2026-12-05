'use strict';

const request = require('supertest');
const jwt = require('jsonwebtoken');
const { createApp } = require('../src/index');
const { getJwtSecret } = require('../src/middleware/auth');

function makeToken(user) {
  return jwt.sign({ sub: user.id, email: user.email }, getJwtSecret(), {
    expiresIn: '1h',
  });
}

describe('Admin Dashboard API & Web Panel', () => {
  const normalUser = {
    id: 2,
    username: 'budi',
    nama: 'Budi',
    email: 'budi@example.com',
    role: 'user',
    banned_at: null,
  };
  const adminUser = {
    id: 1,
    username: 'admin',
    nama: 'Admin Droptix',
    email: 'admin@droptix.id',
    role: 'admin',
    banned_at: null,
  };

  const userToken = makeToken(normalUser);
  const adminToken = makeToken(adminUser);

  let app;
  let mockDb;
  let banners;

  beforeEach(() => {
    banners = [
      {
        id: 1,
        type: 'standard',
        title: 'Promo Konser',
        target_type: 'category',
        target_payload: 'konser-festival',
        image_url: '/uploads/banner1.png',
        urutan: 1,
        is_active: true,
      },
    ];

    mockDb = {
      query: jest.fn(async (sql, params = []) => {
        if (sql.includes('FROM users') && sql.includes('WHERE id = $1')) {
          const id = Number(params[0]);
          if (id === 1) return { rows: [adminUser] };
          if (id === 2) return { rows: [normalUser] };
          return { rows: [] };
        }

        if (sql.includes('AS users_total')) {
          return {
            rows: [
              {
                users_total: 10,
                users_banned: 1,
                listings_active: 14,
                listings_hidden: 2,
                listings_total: 16,
                events_total: 8,
                events_hidden: 0,
                reports_new: 3,
                reports_total: 5,
                banners_active: banners.filter((b) => b.is_active).length,
              },
            ],
          };
        }

        if (sql.includes('FROM reports r') && sql.includes('LIMIT 5')) {
          return { rows: [] };
        }
        if (sql.includes('FROM listings l') && sql.includes('LIMIT 5')) {
          return { rows: [] };
        }

        if (sql.includes('FROM banners') && sql.includes('ORDER BY urutan')) {
          return { rows: banners };
        }

        if (sql.startsWith('INSERT INTO banners')) {
          const created = {
            id: banners.length + 1,
            type: params[0],
            badge: params[1],
            title: params[2],
            subtitle: params[3],
            cta_label: params[4],
            target_type: params[5],
            target_payload: params[6],
            image_url: params[7],
            urutan: params[8],
            is_active: params[9],
          };
          banners.push(created);
          return { rows: [created] };
        }

        if (sql.startsWith('UPDATE banners SET')) {
          const id = Number(params[params.length - 1]);
          const found = banners.find((b) => b.id === id);
          if (!found) return { rows: [] };
          found.is_active = false;
          return { rows: [found] };
        }

        if (sql.startsWith('DELETE FROM banners')) {
          const id = Number(params[0]);
          const idx = banners.findIndex((b) => b.id === id);
          if (idx === -1) return { rowCount: 0, rows: [] };
          banners.splice(idx, 1);
          return { rowCount: 1, rows: [] };
        }

        if (sql.startsWith('UPDATE users') && sql.includes('banned_at')) {
          const id = Number(params[1]);
          if (id === 2) {
            return {
              rows: [{ ...normalUser, banned_at: params[0] ? new Date().toISOString() : null }],
            };
          }
          return { rows: [] };
        }

        return { rows: [], rowCount: 0 };
      }),
    };

    app = createApp({ db: mockDb, useRateLimit: false, io: null });
  });

  test('GET /admin menyajikan halaman HTML Droptix Admin Dashboard', async () => {
    const res = await request(app).get('/admin/');
    expect(res.status).toBe(200);
    expect(res.text).toContain('Droptix Admin');
  });

  test('User biasa ditolak (403) saat mengakses /api/v1/admin/overview', async () => {
    const res = await request(app)
      .get('/api/v1/admin/overview')
      .set('Authorization', `Bearer ${userToken}`);
    expect(res.status).toBe(403);
    expect(res.body.error.code).toBe('FORBIDDEN');
  });

  test('Admin dapat mengakses /api/v1/admin/overview', async () => {
    const res = await request(app)
      .get('/api/v1/admin/overview')
      .set('Authorization', `Bearer ${adminToken}`);
    expect(res.status).toBe(200);
    expect(res.body.data.stats.users_total).toBe(10);
    expect(res.body.data.stats.reports_new).toBe(3);
  });

  test('Admin dapat melakukan CRUD banner Home', async () => {
    const createRes = await request(app)
      .post('/api/v1/admin/banners')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({
        title: 'Banner Baru TIX ID',
        target_type: 'filter',
        target_payload: 'last_minute',
        image_url: '/uploads/new-banner.png',
        urutan: 2,
        is_active: true,
      });
    expect(createRes.status).toBe(201);
    expect(createRes.body.data.title).toBe('Banner Baru TIX ID');

    const patchRes = await request(app)
      .patch(`/api/v1/admin/banners/${createRes.body.data.id}`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ is_active: false });
    expect(patchRes.status).toBe(200);
    expect(patchRes.body.data.is_active).toBe(false);

    const delRes = await request(app)
      .delete(`/api/v1/admin/banners/${createRes.body.data.id}`)
      .set('Authorization', `Bearer ${adminToken}`);
    expect(delRes.status).toBe(200);
    expect(delRes.body.data.deleted).toBe(true);
  });

  test('Admin tidak bisa membekukan akun sendiri, tapi bisa membekukan user lain', async () => {
    const selfRes = await request(app)
      .patch('/api/v1/admin/users/1/ban')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ banned: true });
    expect(selfRes.status).toBe(422);

    const banRes = await request(app)
      .patch('/api/v1/admin/users/2/ban')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ banned: true });
    expect(banRes.status).toBe(200);
    expect(banRes.body.data.banned_at).toBeTruthy();
  });
});
