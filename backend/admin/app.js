'use strict';

(() => {
  const TOKEN_KEY = 'droptix_admin_token';
  const USER_KEY = 'droptix_admin_user';

  const state = {
    token: localStorage.getItem(TOKEN_KEY) || '',
    user: JSON.parse(localStorage.getItem(USER_KEY) || 'null'),
    activeTab: 'overview',
    reportStatus: 'all',
    listingStatus: 'all',
    eventStatus: 'all',
    userStatus: 'all',
    banners: [],
  };

  const TAB_META = {
    overview: {
      title: 'Ringkasan',
      subtitle: 'Pantau kondisi platform Droptix secara real-time.',
    },
    reports: {
      title: 'Moderasi Laporan',
      subtitle: 'Tinjau laporan pengguna, sembunyikan konten bermasalah, atau bekukan akun.',
    },
    banners: {
      title: 'Banner Home',
      subtitle: 'Upload gambar banner bergaya TIX ID, atur urutan slide, dan tujuan kliknya.',
    },
    listings: {
      title: 'Listing Tiket',
      subtitle: 'Pantau, sembunyikan, atau hapus listing tiket yang melanggar aturan.',
    },
    events: {
      title: 'Acara / Event',
      subtitle: 'Kelola visibilitas halaman event yang tampil di aplikasi Droptix.',
    },
    users: {
      title: 'Pengguna',
      subtitle: 'Kelola akun pengguna serta status pembekuan (ban).',
    },
  };

  // --- Helpers ---
  function $(id) {
    return document.getElementById(id);
  }

  function escapeHtml(val) {
    return String(val ?? '')
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;')
      .replace(/'/g, '&#39;');
  }

  function formatRupiah(num) {
    return 'Rp ' + Number(num || 0).toLocaleString('id-ID');
  }

  function formatDate(iso) {
    if (!iso) return '-';
    const d = new Date(iso);
    if (Number.isNaN(d.getTime())) return '-';
    return d.toLocaleDateString('id-ID', {
      day: '2-digit',
      month: 'short',
      year: 'numeric',
    });
  }

  let toastTimer = null;
  function showToast(msg, isError = false) {
    const el = $('toast');
    el.textContent = msg;
    el.className = isError ? 'toast error' : 'toast';
    el.hidden = false;
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => {
      el.hidden = true;
    }, 3200);
  }

  async function api(path, options = {}) {
    const headers = { ...(options.headers || {}) };
    if (state.token) {
      headers.Authorization = `Bearer ${state.token}`;
    }
    if (options.body && !(options.body instanceof FormData)) {
      headers['Content-Type'] = 'application/json';
    }

    const res = await fetch(path, { ...options, headers });
    const json = await res.json().catch(() => ({}));

    if (res.status === 401 || res.status === 403) {
      const msg = json?.error?.message || 'Sesi berakhir atau tidak memiliki akses admin.';
      if (path.startsWith('/api/v1/admin')) {
        logout();
        showToast(msg, true);
      }
      throw new Error(msg);
    }

    if (!res.ok) {
      const detail = json?.error?.details?.[0]?.message;
      throw new Error(detail || json?.error?.message || 'Permintaan gagal.');
    }
    return json;
  }

  // --- Auth Flow ---
  function showLogin() {
    $('login-view').hidden = false;
    $('dashboard-view').hidden = true;
  }

  function showDashboard() {
    $('login-view').hidden = true;
    $('dashboard-view').hidden = false;
    const name = state.user?.nama || 'Admin Droptix';
    $('admin-name').textContent = name;
    $('admin-email').textContent = state.user?.email || '';
    $('admin-avatar').textContent = name.charAt(0).toUpperCase();
    loadActiveTab();
  }

  function logout() {
    state.token = '';
    state.user = null;
    localStorage.removeItem(TOKEN_KEY);
    localStorage.removeItem(USER_KEY);
    showLogin();
  }

  $('login-form').addEventListener('submit', async (e) => {
    e.preventDefault();
    const errEl = $('login-error');
    const submitBtn = $('login-submit');
    errEl.hidden = true;
    submitBtn.disabled = true;
    submitBtn.textContent = 'Memeriksa…';

    try {
      const email = $('login-email').value.trim();
      const password = $('login-password').value;
      const res = await api('/api/v1/auth/login', {
        method: 'POST',
        body: JSON.stringify({ email, password }),
      });

      const { token, user } = res.data;
      if (user.role !== 'admin') {
        throw new Error('Akun ini tidak memiliki hak akses admin.');
      }

      state.token = token;
      state.user = user;
      localStorage.setItem(TOKEN_KEY, token);
      localStorage.setItem(USER_KEY, JSON.stringify(user));
      $('login-password').value = '';
      showDashboard();
    } catch (err) {
      errEl.textContent = err.message;
      errEl.hidden = false;
    } finally {
      submitBtn.disabled = false;
      submitBtn.textContent = 'Masuk Dashboard';
    }
  });

  $('logout-btn').addEventListener('click', logout);
  $('refresh-btn').addEventListener('click', () => loadActiveTab(true));

  // --- Navigation ---
  function switchTab(tab) {
    state.activeTab = tab;
    document.querySelectorAll('.nav-item').forEach((btn) => {
      btn.classList.toggle('active', btn.dataset.tab === tab);
    });
    document.querySelectorAll('.tab-panel').forEach((panel) => {
      panel.hidden = panel.id !== `tab-${tab}`;
    });
    const meta = TAB_META[tab] || TAB_META.overview;
    $('page-title').textContent = meta.title;
    $('page-subtitle').textContent = meta.subtitle;
    loadActiveTab();
  }

  document.querySelectorAll('.nav-item').forEach((btn) => {
    btn.addEventListener('click', () => switchTab(btn.dataset.tab));
  });

  document.querySelectorAll('[data-jump]').forEach((btn) => {
    btn.addEventListener('click', () => switchTab(btn.dataset.jump));
  });

  function loadActiveTab(showNotice = false) {
    const loaders = {
      overview: loadOverview,
      reports: loadReports,
      banners: loadBanners,
      listings: loadListings,
      events: loadEvents,
      users: loadUsers,
    };
    const fn = loaders[state.activeTab];
    if (fn) {
      fn().then(() => {
        if (showNotice) showToast('Data diperbarui.');
      }).catch((err) => showToast(err.message, true));
    }
  }

  function updateReportBadge(count) {
    const badge = $('nav-reports-badge');
    const n = Number(count || 0);
    badge.textContent = n > 99 ? '99+' : String(n);
    badge.hidden = n <= 0;
  }

  // --- 1. Overview ---
  async function loadOverview() {
    const { data } = await api('/api/v1/admin/overview');
    const s = data.stats;
    updateReportBadge(s.reports_new);

    $('kpi-grid').innerHTML = `
      <div class="kpi-card">
        <div class="kpi-label">Total Pengguna</div>
        <div class="kpi-value">${escapeHtml(s.users_total)}</div>
        <div class="kpi-sub">${escapeHtml(s.users_banned)} akun dibekukan</div>
      </div>
      <div class="kpi-card">
        <div class="kpi-label">Listing Aktif</div>
        <div class="kpi-value accent">${escapeHtml(s.listings_active)}</div>
        <div class="kpi-sub">${escapeHtml(s.listings_total)} total · ${escapeHtml(s.listings_hidden)} disembunyikan</div>
      </div>
      <div class="kpi-card">
        <div class="kpi-label">Total Event &amp; Banner</div>
        <div class="kpi-value">${escapeHtml(s.events_total)}</div>
        <div class="kpi-sub">${escapeHtml(s.events_hidden)} event hidden · ${escapeHtml(s.banners_active)} banner aktif</div>
      </div>
      <div class="kpi-card">
        <div class="kpi-label">Laporan Baru</div>
        <div class="kpi-value ${s.reports_new > 0 ? 'urgent' : ''}">${escapeHtml(s.reports_new)}</div>
        <div class="kpi-sub">${escapeHtml(s.reports_total)} total laporan masuk</div>
      </div>
    `;

    const repList = data.recent_reports || [];
    $('overview-reports').innerHTML = repList.length
      ? repList
          .map(
            (r) => `
          <div class="compact-row">
            <div class="compact-main">
              <div class="compact-title">${escapeHtml(r.target_type.toUpperCase())} #${escapeHtml(r.target_id)} · ${escapeHtml(r.alasan)}</div>
              <div class="compact-sub">Pelapor: ${escapeHtml(r.reporter_nama)} · ${escapeHtml(formatDate(r.created_at))}</div>
            </div>
            ${renderReportStatusBadge(r.status)}
          </div>`
          )
          .join('')
      : '<div class="compact-sub">Belum ada laporan masuk.</div>';

    const listRows = data.recent_listings || [];
    $('overview-listings').innerHTML = listRows.length
      ? listRows
          .map(
            (l) => `
          <div class="compact-row">
            <div class="compact-main">
              <div class="compact-title">${escapeHtml(l.event_nama)}</div>
              <div class="compact-sub">${escapeHtml(l.seller_nama)} · ${escapeHtml(l.kota)} · ${escapeHtml(formatRupiah(l.harga))}</div>
            </div>
            ${l.hidden ? '<span class="badge badge-urgent">Hidden</span>' : '<span class="badge badge-teal">Tampil</span>'}
          </div>`
          )
          .join('')
      : '<div class="compact-sub">Belum ada listing tiket.</div>';
  }

  function renderReportStatusBadge(status) {
    if (status === 'baru') return '<span class="badge badge-urgent">Baru</span>';
    if (status === 'ditinjau') return '<span class="badge badge-warn">Ditinjau</span>';
    return '<span class="badge badge-success">Selesai</span>';
  }

  // --- 2. Reports ---
  $('report-filters').addEventListener('click', (e) => {
    const btn = e.target.closest('.pill');
    if (!btn) return;
    state.reportStatus = btn.dataset.status;
    $('report-filters').querySelectorAll('.pill').forEach((p) => {
      p.classList.toggle('active', p === btn);
    });
    loadReports().catch((err) => showToast(err.message, true));
  });

  async function loadReports() {
    const { data } = await api(`/api/v1/admin/reports?status=${encodeURIComponent(state.reportStatus)}`);
    if (state.reportStatus === 'all') {
      updateReportBadge(data.filter((r) => r.status === 'baru').length);
    }

    const tbody = $('reports-tbody');
    if (!data.length) {
      tbody.innerHTML = '<tr><td colspan="6" class="empty-cell">Tidak ada laporan pada filter ini.</td></tr>';
      return;
    }

    tbody.innerHTML = data
      .map((r) => {
        const canHide = r.target_type === 'listing' || r.target_type === 'event';
        const canBan = r.target_type === 'user' || r.target_type === 'listing';
        return `
          <tr>
            <td>#${escapeHtml(r.id)}</td>
            <td>
              <div class="cell-title">${escapeHtml(r.target_label || `${r.target_type} #${r.target_id}`)}</div>
              <div class="cell-sub">${escapeHtml(r.target_type.toUpperCase())} #${escapeHtml(r.target_id)} ${r.target_moderated ? '· Sudah ditindak' : ''}</div>
            </td>
            <td>
              <div class="cell-title">${escapeHtml(r.alasan)}</div>
              <div class="cell-sub">${escapeHtml(r.keterangan || 'Tanpa keterangan tambahan')}</div>
            </td>
            <td>
              <div class="cell-title">${escapeHtml(r.reporter_nama)}</div>
              <div class="cell-sub">${escapeHtml(formatDate(r.created_at))}</div>
            </td>
            <td>${renderReportStatusBadge(r.status)}</td>
            <td>
              <div class="actions-row">
                ${r.status === 'baru' ? `<button type="button" class="btn btn-ghost btn-xs" data-rep-id="${r.id}" data-rep-status="ditinjau">Tinjau</button>` : ''}
                ${canHide ? `<button type="button" class="btn btn-danger btn-xs" data-rep-id="${r.id}" data-rep-action="hide_target">Hide ${escapeHtml(r.target_type)}</button>` : ''}
                ${canBan ? `<button type="button" class="btn btn-danger btn-xs" data-rep-id="${r.id}" data-rep-action="ban_user">Ban User</button>` : ''}
                ${r.status !== 'selesai' ? `<button type="button" class="btn btn-success btn-xs" data-rep-id="${r.id}" data-rep-status="selesai">Selesai</button>` : ''}
              </div>
            </td>
          </tr>
        `;
      })
      .join('');
  }

  $('reports-tbody').addEventListener('click', async (e) => {
    const btn = e.target.closest('button[data-rep-id]');
    if (!btn) return;
    const id = btn.dataset.repId;
    const payload = {};
    if (btn.dataset.repStatus) payload.status = btn.dataset.repStatus;
    if (btn.dataset.repAction) {
      if (!confirm('Lanjutkan tindakan moderasi ini?')) return;
      payload.action = btn.dataset.repAction;
    }
    try {
      await api(`/api/v1/admin/reports/${id}`, {
        method: 'PATCH',
        body: JSON.stringify(payload),
      });
      showToast('Laporan berhasil diperbarui.');
      await loadReports();
    } catch (err) {
      showToast(err.message, true);
    }
  });

  // --- 3. Banners ---
  async function loadBanners() {
    const { data } = await api('/api/v1/admin/banners');
    state.banners = data;
    const grid = $('banners-grid');

    if (!data.length) {
      grid.innerHTML = '<div class="panel empty-cell">Belum ada banner. Klik "+ Tambah Banner" untuk memulai.</div>';
      return;
    }

    grid.innerHTML = data
      .map(
        (b) => `
      <article class="banner-card">
        <div class="banner-thumb">
          ${
            b.image_url
              ? `<img src="${escapeHtml(b.image_url)}" alt="${escapeHtml(b.title)}" loading="lazy" />`
              : '<div class="banner-thumb-empty">Belum ada gambar artwork</div>'
          }
        </div>
        <div class="banner-body">
          <div class="banner-meta-row">
            <span class="badge badge-teal">Urutan #${escapeHtml(b.urutan)}</span>
            ${b.is_active ? '<span class="badge badge-success">Aktif</span>' : '<span class="badge badge-muted">Nonaktif</span>'}
          </div>
          <div class="cell-title">${escapeHtml(b.title)}</div>
          ${b.subtitle ? `<div class="cell-sub">${escapeHtml(b.subtitle)}</div>` : ''}
          <div class="cell-sub">Target: ${escapeHtml(b.target_type)} ${b.target_payload ? `→ ${escapeHtml(b.target_payload)}` : ''}</div>
          <div class="actions-row">
            <button type="button" class="btn btn-ghost btn-xs" data-banner-edit="${b.id}">Edit</button>
            <button type="button" class="btn btn-ghost btn-xs" data-banner-toggle="${b.id}" data-active="${b.is_active}">
              ${b.is_active ? 'Nonaktifkan' : 'Aktifkan'}
            </button>
            <button type="button" class="btn btn-danger btn-xs" data-banner-del="${b.id}">Hapus</button>
          </div>
        </div>
      </article>`
      )
      .join('');
  }

  const bannerDialog = $('banner-dialog');

  function setBannerPreview(url) {
    const box = $('banner-preview-box');
    if (url) {
      box.innerHTML = `<img src="${escapeHtml(url)}" alt="Pratinjau Banner" />`;
    } else {
      box.innerHTML = '<span class="preview-placeholder">Pratinjau Banner 5:2 (1500 × 600 px)</span>';
    }
  }

  function openBannerModal(banner = null) {
    $('banner-form-error').hidden = true;
    $('banner-file').value = '';
    if (banner) {
      $('banner-modal-title').textContent = 'Edit Banner Home';
      $('banner-id').value = banner.id;
      $('banner-title').value = banner.title || '';
      $('banner-subtitle').value = banner.subtitle || '';
      $('banner-image-url').value = banner.image_url || '';
      $('banner-target-type').value = banner.target_type || 'search';
      $('banner-target-payload').value = banner.target_payload || '';
      $('banner-urutan').value = banner.urutan ?? 1;
      $('banner-active').checked = Boolean(banner.is_active);
      setBannerPreview(banner.image_url || '');
    } else {
      $('banner-modal-title').textContent = 'Tambah Banner Home';
      $('banner-id').value = '';
      $('banner-title').value = '';
      $('banner-subtitle').value = '';
      $('banner-image-url').value = '';
      $('banner-target-type').value = 'category';
      $('banner-target-payload').value = '';
      $('banner-urutan').value = state.banners.length + 1;
      $('banner-active').checked = true;
      setBannerPreview('');
    }
    bannerDialog.showModal();
  }

  $('add-banner-btn').addEventListener('click', () => openBannerModal(null));
  $('banner-modal-close').addEventListener('click', () => bannerDialog.close());
  $('banner-cancel-btn').addEventListener('click', () => bannerDialog.close());
  bannerDialog.addEventListener('click', (e) => {
    if (e.target === bannerDialog) bannerDialog.close();
  });

  $('banner-image-url').addEventListener('input', (e) => {
    setBannerPreview(e.target.value.trim());
  });

  $('banner-upload-btn').addEventListener('click', async () => {
    const fileInput = $('banner-file');
    const file = fileInput.files?.[0];
    if (!file) {
      showToast('Pilih file gambar terlebih dahulu.', true);
      return;
    }
    const btn = $('banner-upload-btn');
    btn.disabled = true;
    btn.textContent = 'Mengunggah…';
    try {
      const fd = new FormData();
      fd.append('file', file);
      const res = await api('/api/v1/uploads', { method: 'POST', body: fd });
      const url = res.data.url;
      $('banner-image-url').value = url;
      setBannerPreview(url);
      showToast('Gambar banner berhasil diunggah.');
    } catch (err) {
      showToast(err.message, true);
    } finally {
      btn.disabled = false;
      btn.textContent = 'Upload Gambar';
    }
  });

  $('banner-form').addEventListener('submit', async (e) => {
    e.preventDefault();
    const errEl = $('banner-form-error');
    errEl.hidden = true;
    const id = $('banner-id').value;
    const payload = {
      type: 'standard',
      title: $('banner-title').value.trim(),
      subtitle: $('banner-subtitle').value.trim() || null,
      image_url: $('banner-image-url').value.trim() || null,
      target_type: $('banner-target-type').value,
      target_payload: $('banner-target-payload').value.trim() || null,
      urutan: Number($('banner-urutan').value || 1),
      is_active: $('banner-active').checked,
    };

    try {
      if (id) {
        await api(`/api/v1/admin/banners/${id}`, {
          method: 'PATCH',
          body: JSON.stringify(payload),
        });
        showToast('Banner diperbarui.');
      } else {
        await api('/api/v1/admin/banners', {
          method: 'POST',
          body: JSON.stringify(payload),
        });
        showToast('Banner baru ditambahkan.');
      }
      bannerDialog.close();
      await loadBanners();
    } catch (err) {
      errEl.textContent = err.message;
      errEl.hidden = false;
    }
  });

  $('banners-grid').addEventListener('click', async (e) => {
    const editBtn = e.target.closest('[data-banner-edit]');
    if (editBtn) {
      const b = state.banners.find((x) => String(x.id) === editBtn.dataset.bannerEdit);
      if (b) openBannerModal(b);
      return;
    }

    const toggleBtn = e.target.closest('[data-banner-toggle]');
    if (toggleBtn) {
      const id = toggleBtn.dataset.bannerToggle;
      const nextActive = toggleBtn.dataset.active !== 'true';
      try {
        await api(`/api/v1/admin/banners/${id}`, {
          method: 'PATCH',
          body: JSON.stringify({ is_active: nextActive }),
        });
        showToast(nextActive ? 'Banner diaktifkan.' : 'Banner dinonaktifkan.');
        await loadBanners();
      } catch (err) {
        showToast(err.message, true);
      }
      return;
    }

    const delBtn = e.target.closest('[data-banner-del]');
    if (delBtn) {
      if (!confirm('Hapus banner ini secara permanen?')) return;
      try {
        await api(`/api/v1/admin/banners/${delBtn.dataset.bannerDel}`, { method: 'DELETE' });
        showToast('Banner dihapus.');
        await loadBanners();
      } catch (err) {
        showToast(err.message, true);
      }
    }
  });

  // --- 4. Listings ---
  let listingTimer = null;
  $('listings-search').addEventListener('input', () => {
    clearTimeout(listingTimer);
    listingTimer = setTimeout(() => loadListings().catch((e) => showToast(e.message, true)), 260);
  });

  $('listing-filters').addEventListener('click', (e) => {
    const btn = e.target.closest('.pill');
    if (!btn) return;
    state.listingStatus = btn.dataset.status;
    $('listing-filters').querySelectorAll('.pill').forEach((p) => p.classList.toggle('active', p === btn));
    loadListings().catch((err) => showToast(err.message, true));
  });

  async function loadListings() {
    const q = $('listings-search').value.trim();
    const { data } = await api(
      `/api/v1/admin/listings?status=${encodeURIComponent(state.listingStatus)}&q=${encodeURIComponent(q)}`
    );
    const tbody = $('listings-tbody');
    if (!data.length) {
      tbody.innerHTML = '<tr><td colspan="6" class="empty-cell">Tidak ada listing ditemukan.</td></tr>';
      return;
    }
    tbody.innerHTML = data
      .map((l) => {
        const sisa = Number(l.jumlah_total) - Number(l.jumlah_terjual);
        return `
          <tr>
            <td>
              <div class="cell-title">${escapeHtml(l.event_nama)}</div>
              <div class="cell-sub">${escapeHtml(l.kota)} · ${escapeHtml(formatDate(l.waktu_acara))}</div>
            </td>
            <td>
              <div class="cell-title">${escapeHtml(l.seller_nama)}</div>
              <div class="cell-sub">${escapeHtml(l.seller_email)}</div>
            </td>
            <td>
              <div class="cell-title">${escapeHtml(formatRupiah(l.harga))}</div>
              <div class="cell-sub">Sisa ${escapeHtml(sisa)} / ${escapeHtml(l.jumlah_total)} tiket</div>
            </td>
            <td><span class="badge badge-muted">${escapeHtml(l.jenis)}</span></td>
            <td>${l.hidden ? '<span class="badge badge-urgent">Disembunyikan</span>' : '<span class="badge badge-success">Tampil</span>'}</td>
            <td>
              <div class="actions-row">
                <button type="button" class="btn btn-ghost btn-xs" data-list-hide="${l.id}" data-hidden="${l.hidden}">
                  ${l.hidden ? 'Tampilkan' : 'Sembunyikan'}
                </button>
                <button type="button" class="btn btn-danger btn-xs" data-list-del="${l.id}">Hapus</button>
              </div>
            </td>
          </tr>
        `;
      })
      .join('');
  }

  $('listings-tbody').addEventListener('click', async (e) => {
    const hideBtn = e.target.closest('[data-list-hide]');
    if (hideBtn) {
      const nextHidden = hideBtn.dataset.hidden !== 'true';
      try {
        await api(`/api/v1/admin/listings/${hideBtn.dataset.listHide}`, {
          method: 'PATCH',
          body: JSON.stringify({ hidden: nextHidden }),
        });
        showToast(nextHidden ? 'Listing disembunyikan.' : 'Listing ditampilkan kembali.');
        await loadListings();
      } catch (err) {
        showToast(err.message, true);
      }
      return;
    }
    const delBtn = e.target.closest('[data-list-del]');
    if (delBtn) {
      if (!confirm('Hapus listing ini?')) return;
      try {
        await api(`/api/v1/admin/listings/${delBtn.dataset.listDel}`, { method: 'DELETE' });
        showToast('Listing dihapus.');
        await loadListings();
      } catch (err) {
        showToast(err.message, true);
      }
    }
  });

  // --- 5. Events ---
  let eventTimer = null;
  $('events-search').addEventListener('input', () => {
    clearTimeout(eventTimer);
    eventTimer = setTimeout(() => loadEvents().catch((e) => showToast(e.message, true)), 260);
  });

  $('event-filters').addEventListener('click', (e) => {
    const btn = e.target.closest('.pill');
    if (!btn) return;
    state.eventStatus = btn.dataset.status;
    $('event-filters').querySelectorAll('.pill').forEach((p) => p.classList.toggle('active', p === btn));
    loadEvents().catch((err) => showToast(err.message, true));
  });

  async function loadEvents() {
    const q = $('events-search').value.trim();
    const { data } = await api(
      `/api/v1/admin/events?status=${encodeURIComponent(state.eventStatus)}&q=${encodeURIComponent(q)}`
    );
    const tbody = $('events-tbody');
    if (!data.length) {
      tbody.innerHTML = '<tr><td colspan="6" class="empty-cell">Tidak ada event ditemukan.</td></tr>';
      return;
    }
    tbody.innerHTML = data
      .map(
        (ev) => `
      <tr>
        <td>
          <div class="cell-title">${escapeHtml(ev.nama)}</div>
          <div class="cell-sub">${escapeHtml(formatDate(ev.tanggal))}</div>
        </td>
        <td><span class="badge badge-teal">${escapeHtml(ev.category_nama)}</span></td>
        <td>
          <div class="cell-title">${escapeHtml(ev.venue_nama || 'Fleksibel')}</div>
          <div class="cell-sub">${escapeHtml(ev.venue_kota || '-')}</div>
        </td>
        <td>${escapeHtml(ev.listings_count)} tiket</td>
        <td>${ev.hidden ? '<span class="badge badge-urgent">Disembunyikan</span>' : '<span class="badge badge-success">Tampil</span>'}</td>
        <td>
          <button type="button" class="btn btn-ghost btn-xs" data-ev-hide="${ev.id}" data-hidden="${ev.hidden}">
            ${ev.hidden ? 'Tampilkan' : 'Sembunyikan'}
          </button>
        </td>
      </tr>`
      )
      .join('');
  }

  $('events-tbody').addEventListener('click', async (e) => {
    const btn = e.target.closest('[data-ev-hide]');
    if (!btn) return;
    const nextHidden = btn.dataset.hidden !== 'true';
    try {
      await api(`/api/v1/admin/events/${btn.dataset.evHide}`, {
        method: 'PATCH',
        body: JSON.stringify({ hidden: nextHidden }),
      });
      showToast(nextHidden ? 'Event disembunyikan.' : 'Event ditampilkan kembali.');
      await loadEvents();
    } catch (err) {
      showToast(err.message, true);
    }
  });

  // --- 6. Users ---
  let userTimer = null;
  $('users-search').addEventListener('input', () => {
    clearTimeout(userTimer);
    userTimer = setTimeout(() => loadUsers().catch((e) => showToast(e.message, true)), 260);
  });

  $('user-filters').addEventListener('click', (e) => {
    const btn = e.target.closest('.pill');
    if (!btn) return;
    state.userStatus = btn.dataset.status;
    $('user-filters').querySelectorAll('.pill').forEach((p) => p.classList.toggle('active', p === btn));
    loadUsers().catch((err) => showToast(err.message, true));
  });

  async function loadUsers() {
    const q = $('users-search').value.trim();
    const { data } = await api(
      `/api/v1/admin/users?status=${encodeURIComponent(state.userStatus)}&q=${encodeURIComponent(q)}`
    );
    const tbody = $('users-tbody');
    if (!data.length) {
      tbody.innerHTML = '<tr><td colspan="7" class="empty-cell">Tidak ada pengguna ditemukan.</td></tr>';
      return;
    }
    tbody.innerHTML = data
      .map((u) => {
        const isBanned = Boolean(u.banned_at);
        const isAdmin = u.role === 'admin';
        return `
          <tr>
            <td>
              <div class="cell-title">${escapeHtml(u.nama)}</div>
              <div class="cell-sub">@${escapeHtml(u.username || '-')} · Gabung ${escapeHtml(formatDate(u.created_at))}</div>
            </td>
            <td>${escapeHtml(u.email)}</td>
            <td>${escapeHtml(u.kota || '-')}</td>
            <td>${isAdmin ? '<span class="badge badge-teal">Admin</span>' : '<span class="badge badge-muted">User</span>'}</td>
            <td>${escapeHtml(u.listings_count)}</td>
            <td>${isBanned ? '<span class="badge badge-urgent">Dibekukan</span>' : '<span class="badge badge-success">Aktif</span>'}</td>
            <td>
              ${
                isAdmin
                  ? '<span class="cell-sub">Dilindungi</span>'
                  : `<button type="button" class="btn ${isBanned ? 'btn-success' : 'btn-danger'} btn-xs" data-user-ban="${u.id}" data-banned="${isBanned}">
                      ${isBanned ? 'Aktifkan' : 'Bekukan'}
                    </button>`
              }
            </td>
          </tr>
        `;
      })
      .join('');
  }

  $('users-tbody').addEventListener('click', async (e) => {
    const btn = e.target.closest('[data-user-ban]');
    if (!btn) return;
    const nextBanned = btn.dataset.banned !== 'true';
    const msg = nextBanned ? 'Bekukan akun pengguna ini?' : 'Aktifkan kembali akun pengguna ini?';
    if (!confirm(msg)) return;
    try {
      await api(`/api/v1/admin/users/${btn.dataset.userBan}/ban`, {
        method: 'PATCH',
        body: JSON.stringify({ banned: nextBanned }),
      });
      showToast(nextBanned ? 'Akun berhasil dibekukan.' : 'Akun diaktifkan kembali.');
      await loadUsers();
    } catch (err) {
      showToast(err.message, true);
    }
  });

  // --- Boot ---
  if (state.token && state.user?.role === 'admin') {
    showDashboard();
  } else {
    showLogin();
  }
})();
