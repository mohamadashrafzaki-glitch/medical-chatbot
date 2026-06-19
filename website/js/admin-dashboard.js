if (!api.isLoggedIn()) { window.location.href = '/login'; }
else { const _u = api.getUser(); if (!_u || _u.role !== 'admin') api.logout(); }

// ── Tab switching ──────────────────────────────────────────────────
const PAGE_TITLES = {
  overview: 'Platform Overview', users: 'User Management',
  subscriptions: 'Subscription Management', licenses: 'License Verification',
  appointments: 'Appointments', 'lab-orders': 'Lab Orders',
  audit: 'Audit Logs', analytics: 'Analytics & Insights', settings: 'System Settings', 'access-control': 'Access Control', waitlist: 'Launch Waitlist'
};

function switchTab(tab) {
  document.querySelectorAll('.nav-link').forEach(l => {
    l.classList.remove('bg-teal-700', 'text-white');
    l.classList.add('nav-inactive');
  });
  const active = document.querySelector(`.nav-link[data-tab="${tab}"]`);
  if (active) { active.classList.add('bg-teal-700', 'text-white'); active.classList.remove('nav-inactive'); }
  document.querySelectorAll('section[id^="tab-"]').forEach(s => s.classList.add('hidden'));
  document.getElementById(`tab-${tab}`)?.classList.remove('hidden');
  document.getElementById('page-title').textContent = PAGE_TITLES[tab] || '';
  if (tab === 'overview') { typeof loadAnalytics === 'function' && loadAnalytics(); }
  if (tab === 'users') loadUsers();
  if (tab === 'subscriptions') loadSubscriptions();
  if (tab === 'audit') loadAuditLogs();
  if (tab === 'appointments') loadAdminAppointments();
  if (tab === 'lab-orders') loadLabOrders();
  if (tab === 'licenses') loadLicenses();
  if (tab === 'analytics') loadAnalytics2();
  if (tab === 'access-control') loadAccessControl();
  if (tab === 'waitlist') loadWaitlist();
  if (tab === 'settings') {
    const u = api.getUser();
    if (u) {
      document.getElementById('settings-email').value = u.email || '';
      document.getElementById('settings-fname').value = u.firstName || '';
      document.getElementById('settings-lname').value = u.lastName || '';
      const isDark = document.documentElement.getAttribute('data-theme') === 'dark';
      const btn = document.getElementById('settings-theme-btn');
      const dot = document.getElementById('settings-theme-dot');
      if (btn) { btn.style.background = isDark ? '#00C9A7' : '#e2e8f0'; btn.setAttribute('aria-checked', String(isDark)); }
      if (dot) dot.style.transform = isDark ? 'translateX(28px)' : 'translateX(4px)';
    }
  }
}

document.querySelectorAll('.nav-link[data-tab]').forEach(a => {
  a.addEventListener('click', e => { e.preventDefault(); switchTab(a.dataset.tab); });
});

// ── Analytics ──────────────────────────────────────────────────────
async function loadAnalytics() {
  try {
    const data = await api.get('/admin/analytics');
    const userMap = {};
    data.users.forEach(u => { userMap[u.role] = parseInt(u.count); });
    document.getElementById('stat-users').textContent = Object.values(userMap).reduce((a, b) => a + b, 0);
    document.getElementById('stat-doctors').textContent = userMap.doctor || 0;
    document.getElementById('stat-appointments').textContent = data.appointments.reduce((s, a) => s + parseInt(a.count), 0);
    document.getElementById('stat-revenue').textContent = `$${(parseFloat(data.totalRevenue)||0).toFixed(0)}`;
    document.getElementById('recent-activity').innerHTML = '<span class="text-emerald-600 font-medium">✓</span> All systems operational.';
  } catch (e) {
    console.error(e);
    const ra = document.getElementById('recent-activity');
    if (ra) ra.innerHTML = `<span style="color:var(--error,#ef4444)">Failed to load overview stats.</span>`;
  }
}

// ── Appointment map (F-120: avoid JSON-in-onclick) ─────────────────
const _apptMap = new Map();

// ── Users ──────────────────────────────────────────────────────────
let _currentUserId = null;
let _currentUserData = null;
let _currentUserType = 'patient';

function switchUserType(type) {
  _currentUserType = type;
  const active = 'background:#0d9488;color:#fff';
  const inactive = 'background:#f1f5f9;color:#64748b';
  document.getElementById('pill-patient').style.cssText = type === 'patient' ? active : inactive;
  document.getElementById('pill-provider').style.cssText = type === 'provider' ? active : inactive;
  const roleCol = document.getElementById('th-role');
  if (roleCol) roleCol.style.display = type === 'provider' ? '' : 'none';
  loadUsers();
}

async function loadUsers() {
  const search = (document.getElementById('user-search')?.value || '').trim();
  const mfaBadge = on => on
    ? '<span class="inline-flex items-center px-2 py-0.5 rounded-full text-xs font-medium bg-teal-50 text-teal-700">2FA On</span>'
    : '<span class="inline-flex items-center px-2 py-0.5 rounded-full text-xs font-medium bg-slate-100 text-slate-500">2FA Off</span>';
  try {
    const data = await api.get(`/admin/users?search=${encodeURIComponent(search)}&role=${_currentUserType}`);
    const users = data.users || [];
    const isProvider = _currentUserType === 'provider';
    document.getElementById('users-tbody').innerHTML = users.length === 0
      ? `<tr><td colspan="${isProvider ? 6 : 5}" class="px-6 py-10 text-center text-sm text-slate-400">No users found.</td></tr>`
      : users.map(u => `
        <tr data-user-id="${u.id}" class="border-b border-slate-50 hover:bg-slate-50 transition-colors cursor-pointer">
          <td class="px-6 py-4 text-sm font-medium" style="color:var(--text)">${htmlEscape(u.first_name) || ''} ${htmlEscape(u.last_name) || ''}</td>
          <td class="px-6 py-4 text-sm" style="color:var(--text-secondary)">${htmlEscape(u.email)}</td>
          ${isProvider ? `<td class="px-6 py-4">${roleBadge(u.role)}</td>` : ''}
          <td class="px-6 py-4">${u.is_active
            ? '<span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-emerald-50 text-emerald-700">Active</span>'
            : '<span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-red-50 text-red-700">Inactive</span>'}</td>
          <td class="px-6 py-4">${mfaBadge(u.mfa_enabled)}</td>
          <td class="px-6 py-4 text-sm text-slate-400">${formatDate(u.created_at)}</td>
        </tr>`).join('');
  } catch (e) { console.error(e); }
}

// Delegated click — rows are re-rendered on every loadUsers(), so one
// listener on the static tbody replaces per-row inline onclick handlers.
document.getElementById('users-tbody')?.addEventListener('click', (e) => {
  const row = e.target.closest('tr[data-user-id]');
  if (row) openUserModal(row.dataset.userId);
});

// ── User Detail Modal ──────────────────────────────────────────────
async function openUserModal(userId) {
  _currentUserId = userId;
  _currentUserData = null;
  try {
    const data = await api.get(`/admin/entity-profile/${userId}`);
    _currentUserData = data;
    const u = data.user;
    document.getElementById('udm-id-suffix').textContent = `ID: ${u.id}`;
    document.getElementById('udm-email').textContent = u.email;
    document.getElementById('udm-badges').innerHTML = `
      ${u.is_active
        ? '<span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-emerald-50 text-emerald-700">Active</span>'
        : '<span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-red-50 text-red-700">Inactive</span>'}
      ${roleBadge(u.role)}
      ${u.mfa_enabled
        ? '<span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-teal-50 text-teal-700">2FA On</span>'
        : '<span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-slate-100 text-slate-500">2FA Off</span>'}`;
    document.getElementById('udm-btn-toggle').textContent = u.is_active ? 'Deactivate' : 'Activate';
    document.getElementById('udm-btn-mfa').classList.toggle('hidden', !u.mfa_enabled);
    document.getElementById('udm-btn-delete').classList.toggle('hidden', u.role === 'admin');
    const idRow = document.getElementById('udm-id-type-row');
    if (idRow) {
      if (u.national_id_last4) {
        const label = u.id_type === 'ssn' ? 'SSN' : 'National ID';
        idRow.innerHTML = `<span class="text-xs font-medium" style="color:var(--text-secondary)">${htmlEscape(label)} (last 4):</span>
          <span class="text-xs font-mono ml-1" style="color:var(--text)">****${htmlEscape(u.national_id_last4)}</span>`;
      } else {
        idRow.innerHTML = `<span class="text-xs font-medium" style="color:var(--text-secondary)">Gov. ID:</span>
          <span class="text-xs ml-1" style="color:var(--text-tertiary)">Not added</span>`;
      }
      idRow.classList.remove('hidden');
    }
    const phoneRow = document.getElementById('udm-phone-row');
    if (phoneRow) {
      phoneRow.innerHTML = u.phone
        ? `<span class="text-xs font-medium" style="color:var(--text-secondary)">Phone:</span>
           <span class="text-xs font-mono ml-1" style="color:var(--text)">${htmlEscape(u.phone)}</span>`
        : `<span class="text-xs font-medium" style="color:var(--text-secondary)">Phone:</span>
           <span class="text-xs ml-1" style="color:var(--text-tertiary)">Not added</span>`;
    }
    document.getElementById('udm-reset-panel').classList.add('hidden');
    document.getElementById('udm-reset-email').value = '';
    document.getElementById('user-detail-modal').classList.remove('hidden');
    // Staff panel — providers only
    const PROVIDER_ROLES = ['doctor', 'pharmacy', 'hospital', 'lab'];
    const staffPanel = document.getElementById('udm-staff-panel');
    if (PROVIDER_ROLES.includes(u.role)) {
      staffPanel.classList.remove('hidden');
      renderAdminStaff(data.staff || []);
    } else {
      staffPanel.classList.add('hidden');
    }
    document.getElementById('udm-add-staff-form').classList.add('hidden');
  } catch (e) { toast(e.message || 'Failed to load user', 'error'); }
}

function closeUserModal() {
  document.getElementById('user-detail-modal').classList.add('hidden');
  _currentUserId = null;
  _currentUserData = null;
}

async function udmToggleActive() {
  if (!_currentUserId) return;
  try {
    await api.put(`/admin/users/${_currentUserId}/toggle-active`);
    toast('Status updated');
    loadUsers();
    openUserModal(_currentUserId);
  } catch (e) { toast(e.message, 'error'); }
}

async function udmDisableMfa() {
  if (!_currentUserId) return;
  try {
    await api.put(`/admin/users/${_currentUserId}/disable-mfa`);
    toast('2FA disabled');
    loadUsers();
    openUserModal(_currentUserId);
  } catch (e) { toast(e.message, 'error'); }
}

function udmShowResetForm() {
  document.getElementById('udm-reset-panel').classList.remove('hidden');
}

async function udmSendReset() {
  if (!_currentUserId) return;
  const targetEmail = document.getElementById('udm-reset-email').value.trim();
  if (!targetEmail) { toast('Enter target email', 'error'); return; }
  try {
    await api.post(`/admin/users/${_currentUserId}/send-password-reset`, { targetEmail });
    document.getElementById('udm-reset-panel').classList.add('hidden');
    toast(`Reset sent to ${targetEmail}`);
  } catch (e) { toast(e.message, 'error'); }
}

function udmDelete() {
  if (!_currentUserId || !_currentUserData) return;
  const id = _currentUserId;
  const email = _currentUserData.user.email;
  closeUserModal();
  confirmGdprDelete(id, email);
}

// ── Subscriptions ──────────────────────────────────────────────────
async function loadSubscriptions() {
  try {
    const data = await api.get('/admin/subscriptions');
    document.getElementById('subs-tbody').innerHTML = data.length === 0
      ? '<tr><td colspan="6" class="px-6 py-10 text-center text-sm text-slate-400">No subscriptions found.</td></tr>'
      : data.map(s => `
        <tr class="border-b border-slate-50 hover:bg-slate-50 transition-colors">
          <td class="px-6 py-4 text-sm font-medium">${s.first_name || ''} ${s.last_name || ''}</td>
          <td class="px-6 py-4">${roleBadge(s.role)}</td>
          <td class="px-6 py-4"><span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium ${s.tier === 'premium' ? 'bg-teal-50 text-teal-700' : 'bg-slate-100 text-slate-600'}">${s.tier}</span></td>
          <td class="px-6 py-4 text-sm">$${parseFloat(s.monthly_price || 0).toFixed(2)}<span class="text-slate-400">/mo</span></td>
          <td class="px-6 py-4">${s.is_active
            ? '<span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-emerald-50 text-emerald-700">Active</span>'
            : '<span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-red-50 text-red-700">Inactive</span>'}</td>
          <td class="px-6 py-4">
            <button onclick="upgradeSub('${s.id}','${s.tier}')"
              class="text-xs px-3 py-1.5 rounded-lg font-medium transition-colors duration-150 cursor-pointer ${s.tier === 'basic'
                ? 'bg-teal-600 hover:bg-teal-700 text-white'
                : 'border border-slate-200 hover:bg-slate-100 text-slate-700'}">
              ${s.tier === 'basic' ? 'Upgrade' : 'Downgrade'}
            </button>
          </td>
        </tr>`).join('');
  } catch (e) { console.error(e); }
}

async function upgradeSub(id, currentTier) {
  const newTier = currentTier === 'basic' ? 'premium' : 'basic';
  const features = newTier === 'premium' ? { full_crm: true, inventory: true, revenue: true } : { receive_requests: true, inventory: true };
  try {
    await api.put(`/admin/subscriptions/${id}`, { tier: newTier, features, monthlyPrice: newTier === 'premium' ? 49.99 : 0 });
    loadSubscriptions();
    toast(`Subscription ${newTier === 'premium' ? 'upgraded to Premium' : 'downgraded to Basic'}`);
  } catch (e) { toast(e.message, 'error'); }
}

// ── Licenses ──────────────────────────────────────────────────────
let currentLicView = 'pending';
function setLicView(btn, view) {
  currentLicView = view;
  document.querySelectorAll('.lic-pill').forEach(p => {
    p.classList.remove('bg-white','text-slate-800','shadow-sm');
    p.classList.add('text-slate-500');
  });
  btn.classList.remove('text-slate-500');
  btn.classList.add('bg-white','text-slate-800','shadow-sm');
  loadLicenses();
}

async function loadLicenses() {
  const roles = ['doctor', 'hospital', 'pharmacy', 'lab'];
  const el = document.getElementById('license-list');
  el.innerHTML = '<p class="text-sm text-slate-400">Loading…</p>';
  try {
    const all = await Promise.all(roles.map(r => api.get(`/admin/users?role=${r}&limit=200`).then(d => d.users || [])));
    const allProviders = all.flat().filter(u => u.verification_status);
    const isVerifiedView = currentLicView === 'verified';
    const providers = isVerifiedView
      ? allProviders.filter(u => u.verification_status === 'verified')
      : allProviders.filter(u => u.verification_status !== 'verified');
    if (providers.length === 0) {
      el.className = 'bg-white rounded-xl shadow-sm p-6 text-sm text-slate-500';
      el.innerHTML = isVerifiedView
        ? '<p>No verified providers yet.</p>'
        : '<p>No pending verifications. All providers are verified.</p>';
      return;
    }
    el.className = 'bg-white rounded-xl shadow-sm overflow-hidden';
    const actionCol = isVerifiedView
      ? ''
      : '<th class="text-left px-6 py-3 text-xs font-semibold text-slate-500 uppercase tracking-wide">Actions</th>';
    el.innerHTML = `<div class="overflow-x-auto"><table class="w-full">
      <thead><tr class="border-b border-slate-100 bg-slate-50">
        <th class="text-left px-6 py-3 text-xs font-semibold text-slate-500 uppercase">Entity</th>
        <th class="text-left px-6 py-3 text-xs font-semibold text-slate-500 uppercase">Role</th>
        <th class="text-left px-6 py-3 text-xs font-semibold text-slate-500 uppercase">Email</th>
        <th class="text-left px-6 py-3 text-xs font-semibold text-slate-500 uppercase">License #</th>
        <th class="text-left px-6 py-3 text-xs font-semibold text-slate-500 uppercase">Status</th>
        ${actionCol}
      </tr></thead>
      <tbody>
        ${providers.map(u => {
          const name = u.entity_name || ((u.first_name||'')+(' ')+(u.last_name||'')).trim();
          const statusBadge = u.verification_status==='verified'
            ? '<span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-emerald-50 text-emerald-700">Verified</span>'
            : u.verification_status==='rejected'
              ? '<span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-red-50 text-red-700">Rejected</span>'
              : '<span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-amber-50 text-amber-700">Pending</span>';
          const actions = isVerifiedView ? '' : `
            <td class="px-6 py-4"><div class="flex gap-2">
              <button onclick="verifyLicense('${u.id}','${u.role}','verified')" class="text-xs px-3 py-1.5 bg-emerald-600 hover:bg-emerald-700 text-white rounded-lg font-medium cursor-pointer">Approve</button>
              <button onclick="verifyLicense('${u.id}','${u.role}','rejected')" class="text-xs px-3 py-1.5 border border-red-200 text-red-600 hover:bg-red-50 rounded-lg font-medium cursor-pointer">Reject</button>
            </div></td>`;
          return `<tr class="border-b border-slate-50 hover:bg-slate-50 transition-colors">
            <td class="px-6 py-4 text-sm font-semibold">${name}</td>
            <td class="px-6 py-4">${roleBadge(u.role)}</td>
            <td class="px-6 py-4 text-sm text-slate-500">${u.email}</td>
            <td class="px-6 py-4 text-sm font-mono tabular-nums text-slate-600">${u.license_number||'—'}</td>
            <td class="px-6 py-4">${statusBadge}</td>
            ${actions}
          </tr>`;
        }).join('')}
      </tbody></table></div>`;
  } catch(e) { el.innerHTML = '<p class="text-sm text-red-500">Failed to load license data.</p>'; console.error(e); }
}

async function verifyLicense(userId, entityType, status) {
  try {
    await api.put(`/admin/verify-license/${userId}`, { status, entityType });
    toast(`License ${status === 'verified' ? 'approved' : 'rejected'}`);
    loadLicenses();
  } catch (e) { toast(e.message, 'error'); }
}

// ── Lab Orders ──────────────────────────────────────────────────────
let currentLabStatus = '';

const STATUS_STYLE = {
  pending:         'bg-amber-50 text-amber-700',
  processing:      'bg-blue-50 text-blue-700',
  sample_collected:'bg-purple-50 text-purple-700',
  results_ready:   'bg-teal-50 text-teal-700',
  completed:       'bg-emerald-50 text-emerald-700',
  delivered:       'bg-emerald-50 text-emerald-700',
  cancelled:       'bg-red-50 text-red-700',
};

function setLabFilter(btn, status) {
  currentLabStatus = status;
  document.querySelectorAll('.lab-pill').forEach(p => {
    p.classList.remove('bg-white', 'text-slate-800', 'shadow-sm');
    p.classList.add('text-slate-500');
  });
  btn.classList.remove('text-slate-500');
  btn.classList.add('bg-white', 'text-slate-800', 'shadow-sm');
  loadLabOrders();
}

function _labSkeleton() {
  return Array.from({ length: 5 }, () => `
    <tr class="sk-row border-b border-slate-50">
      <td><span class="sk sk-text" style="width:80px"></span></td>
      <td><span class="sk sk-text" style="width:110px"></span></td>
      <td><span class="sk sk-text" style="width:90px"></span></td>
      <td><span class="sk sk-text" style="width:100px"></span></td>
      <td><span class="sk sk-text" style="width:140px"></span></td>
      <td><span class="sk sk-text" style="width:70px"></span></td>
      <td><span class="sk sk-text" style="width:80px"></span></td>
    </tr>`).join('');
}

async function loadLabOrders() {
  const q = currentLabStatus ? `?status=${currentLabStatus}` : '';
  const tbody = document.getElementById('lab-orders-tbody');
  tbody.innerHTML = _labSkeleton();
  try {
    const data = await api.get(`/admin/lab-orders${q}`);
    const patientName = o => [o.patient_first, o.patient_last].filter(Boolean).join(' ') || 'Unknown';
    const doctorName  = o => o.doctor_first ? `Dr. ${o.doctor_first} ${o.doctor_last || ''}`.trim() : 'Unassigned';
    const tests       = o => (o.items || []).map(i => i.test_name).filter(Boolean).join(', ') || 'None listed';
    tbody.innerHTML = data.length === 0
      ? '<tr><td colspan="7" class="px-6 py-12 text-center text-sm text-slate-400">No lab orders found.</td></tr>'
      : data.map(o => `
        <tr class="border-b border-slate-50 hover:bg-slate-50 transition-colors" data-order-id="${o.id}">
          <td class="px-6 py-4 font-mono text-sm font-semibold text-slate-700">${o.order_number || '—'}</td>
          <td class="px-6 py-4 text-sm">${patientName(o)}</td>
          <td class="px-6 py-4 text-sm text-slate-600">${o.lab_name || 'No lab assigned'}</td>
          <td class="px-6 py-4 text-sm text-slate-500">${doctorName(o)}</td>
          <td class="px-6 py-4 text-sm text-slate-500 max-w-xs truncate" title="${tests(o)}">${tests(o)}</td>
          <td class="px-6 py-4">
            <span class="status-badge inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium ${STATUS_STYLE[o.status] || 'bg-slate-100 text-slate-600'}">
              ${o.status.replace(/_/g, ' ')}
            </span>
          </td>
          <td class="px-6 py-4">
            <select data-id="${o.id}" onchange="updateLabOrderStatus(this)"
              class="text-xs px-2 py-1.5 border border-slate-200 rounded-lg bg-white focus:outline-none focus:ring-2 focus:ring-teal-500 cursor-pointer transition">
              <option value="">Change…</option>
              <option value="pending">Pending</option>
              <option value="processing">Processing</option>
              <option value="sample_collected">Sample Collected</option>
              <option value="results_ready">Results Ready</option>
              <option value="completed">Completed</option>
              <option value="cancelled">Cancelled</option>
            </select>
          </td>
        </tr>`).join('');
  } catch (e) { console.error(e); tbody.innerHTML = '<tr><td colspan="7" class="px-6 py-10 text-center text-sm text-red-400">Failed to load orders.</td></tr>'; }
}

// Optimistic status update — badge flips immediately, rolls back on error
async function updateLabOrderStatus(selectEl) {
  const id = selectEl.dataset.id;
  const status = selectEl.value;
  if (!status) return;
  const badge = selectEl.closest('tr').querySelector('.status-badge');
  const prevClass = badge.className;
  const prevText  = badge.textContent.trim();
  badge.className = `status-badge inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium ${STATUS_STYLE[status] || 'bg-slate-100 text-slate-600'}`;
  badge.textContent = status.replace(/_/g, ' ');
  selectEl.value = '';
  try {
    await api.put(`/admin/lab-orders/${id}/status`, { status });
    toast('Status updated');
  } catch (e) {
    badge.className = prevClass;
    badge.textContent = prevText;
    toast(e.message || 'Update failed', 'error');
  }
}

// ── Audit ──────────────────────────────────────────────────────────
async function loadAuditLogs() {
  try {
    const data = await api.get('/admin/audit-logs');
    document.getElementById('audit-tbody').innerHTML = data.length === 0
      ? '<tr><td colspan="5" class="px-6 py-10 text-center text-sm text-slate-400">No audit logs found.</td></tr>'
      : data.map(l => `
        <tr class="border-b border-slate-50 hover:bg-slate-50 transition-colors">
          <td class="px-6 py-4 text-sm text-slate-400">${new Date(l.created_at).toLocaleString()}</td>
          <td class="px-6 py-4 text-sm font-medium">${htmlEscape(l.email) || 'System'}</td>
          <td class="px-6 py-4 text-sm">${htmlEscape(l.action)}</td>
          <td class="px-6 py-4 text-sm text-slate-500">${htmlEscape(l.resource_type) || '—'}</td>
          <td class="px-6 py-4 text-xs font-mono text-slate-400">${htmlEscape(l.ip_address) || '—'}</td>
        </tr>`).join('');
  } catch (e) { console.error(e); }
}

// ── Appointments ────────────────────────────────────────────────────
const APPT_STATUS_STYLE = {
  pending: 'bg-amber-50 text-amber-700', confirmed: 'bg-emerald-50 text-emerald-700',
  completed: 'bg-blue-50 text-blue-700', cancelled: 'bg-red-50 text-red-700',
};

async function loadAdminAppointments() {
  try {
    const raw = await api.get('/admin/appointments');
    const data = Array.isArray(raw) ? raw : (raw.appointments || []);
    document.getElementById('appts-tbody').innerHTML = data.length === 0
      ? '<tr><td colspan="8" class="px-6 py-10 text-center text-sm text-slate-400">No appointments found.</td></tr>'
      : data.map(a => { _apptMap.set(String(a.id), a); return `
        <tr class="border-b border-slate-50 hover:bg-slate-50 transition-colors">
          <td class="px-6 py-4 text-sm font-medium">${htmlEscape(a.patient_first) || ''} ${htmlEscape(a.patient_last) || ''}</td>
          <td class="px-6 py-4 text-sm text-slate-500">Dr. ${htmlEscape(a.doctor_first) || ''} ${htmlEscape(a.doctor_last) || ''}</td>
          <td class="px-6 py-4 text-sm">${formatDate(a.appointment_date)}</td>
          <td class="px-6 py-4 text-sm">${formatTime(a.start_time)}</td>
          <td class="px-6 py-4 text-sm text-slate-500">${htmlEscape(a.appointment_type) || 'Consultation'}</td>
          <td class="px-6 py-4 text-sm">${a.consultation_fee ? '$' + parseFloat(a.consultation_fee).toFixed(2) : '—'}</td>
          <td class="px-6 py-4">
            <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium ${APPT_STATUS_STYLE[a.status] || 'bg-slate-100 text-slate-600'}">
              ${htmlEscape(a.status)}
            </span>
          </td>
          <td class="px-6 py-4">
            <button onclick="openApptModal('${htmlEscape(String(a.id))}')"
              class="text-xs px-3 py-1.5 border border-slate-200 rounded-lg hover:bg-slate-100 font-medium transition-colors duration-150 cursor-pointer">
              Edit
            </button>
          </td>
        </tr>`;}).join('');
  } catch (e) { console.error(e); }
}

function openApptModal(idOrObj) {
  const a = (typeof idOrObj === 'object') ? idOrObj : _apptMap.get(String(idOrObj));
  if (!a) return;
  document.getElementById('modal-appt-id').value = a.id;
  document.getElementById('modal-date').value = a.appointment_date ? a.appointment_date.split('T')[0] : '';
  document.getElementById('modal-time').value = a.start_time ? a.start_time.substring(0, 5) : '';
  document.getElementById('modal-type').value = a.appointment_type || 'Consultation';
  document.getElementById('modal-status').value = a.status || 'pending';
  document.getElementById('modal-notes').value = a.notes || '';
  document.getElementById('appt-modal').classList.remove('hidden');
}

async function saveAppt() {
  const id = document.getElementById('modal-appt-id').value;
  try {
    await api.put(`/admin/appointments/${id}`, {
      status: document.getElementById('modal-status').value,
      appointmentDate: document.getElementById('modal-date').value,
      startTime: document.getElementById('modal-time').value,
      appointmentType: document.getElementById('modal-type').value,
      notes: document.getElementById('modal-notes').value,
    });
    document.getElementById('appt-modal').classList.add('hidden');
    toast('Appointment updated');
    loadAdminAppointments();
  } catch (e) { toast(e.message || 'Failed to save', 'error'); }
}

// ── Helpers ────────────────────────────────────────────────────────
const ROLE_STYLE = {
  doctor: 'bg-blue-50 text-blue-700', patient: 'bg-slate-100 text-slate-600',
  pharmacy: 'bg-purple-50 text-purple-700', hospital: 'bg-teal-50 text-teal-700',
  lab: 'bg-teal-50 text-teal-700', admin: 'bg-rose-50 text-rose-700',
  staff: 'bg-amber-50 text-amber-700',
};
function roleBadge(role) {
  return `<span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium ${ROLE_STYLE[role] || 'bg-slate-100 text-slate-600'}">${role}</span>`;
}

function toast(msg, type = 'success') {
  const el = document.createElement('div');
  el.className = `px-4 py-3 rounded-xl text-sm font-medium shadow-lg text-white pointer-events-auto ${type === 'error' ? 'bg-red-500' : 'bg-emerald-500'}`;
  el.textContent = msg;
  document.getElementById('toast-container').appendChild(el);
  setTimeout(() => el.remove(), 3000);
}

// ── Profile Menu ───────────────────────────────────────────────────
function toggleProfileMenu() {
  document.getElementById('profile-menu').classList.toggle('hidden');
}
document.addEventListener('click', e => {
  const btn = document.getElementById('profile-btn');
  const menu = document.getElementById('profile-menu');
  if (btn && menu && !btn.contains(e.target) && !menu.contains(e.target)) menu.classList.add('hidden');
});

// ── Settings ───────────────────────────────────────────────────────
async function saveSettingsAccount() {
  const me = api.getUser();
  if (!me) return;
  const fname = document.getElementById('settings-fname').value.trim();
  const lname = document.getElementById('settings-lname').value.trim();
  try {
    await api.put(`/admin/users/${me.id}/profile`, { firstName: fname, lastName: lname });
    document.getElementById('profile-name-display').textContent = (fname + ' ' + lname).trim() || me.email;
    document.getElementById('profile-initial').textContent = (fname || me.email || 'A')[0].toUpperCase();
    toast('Account updated');
  } catch (e) { toast(e.message || 'Failed to save', 'error'); }
}

async function saveSettingsPassword() {
  const me = api.getUser();
  if (!me) return;
  const cur = document.getElementById('settings-cur-pw').value;
  const nw = document.getElementById('settings-new-pw').value;
  if (!cur || !nw) { toast('Both fields required', 'error'); return; }
  try {
    await api.put(`/admin/users/${me.id}/password`, { currentPassword: cur, newPassword: nw });
    document.getElementById('settings-cur-pw').value = '';
    document.getElementById('settings-new-pw').value = '';
    toast('Password changed');
  } catch (e) { toast(e.message || 'Failed to change password', 'error'); }
}

function settingsThemeToggle() {
  const btn = document.getElementById('settings-theme-btn');
  const dot = document.getElementById('settings-theme-dot');
  const isDark = document.documentElement.getAttribute('data-theme') === 'dark';
  const next = isDark ? 'light' : 'dark';
  document.documentElement.setAttribute('data-theme', next);
  localStorage.setItem('medime-theme', next);
  btn.style.background = next === 'dark' ? '#00C9A7' : '#e2e8f0';
  dot.style.transform = next === 'dark' ? 'translateX(28px)' : 'translateX(4px)';
  btn.setAttribute('aria-checked', String(next === 'dark'));
}

// ── Analytics ──────────────────────────────────────────────────────
async function loadAnalytics2() {
  try {
    const data = await api.get('/admin/analytics');
    const userMap = {};
    (data.users || []).forEach(u => { userMap[u.role] = parseInt(u.count) || 0; });

    const apptGroups = {};
    (data.appointments || []).forEach(a => { apptGroups[a.status] = (apptGroups[a.status] || 0) + (parseInt(a.count) || 0); });
    const totalAppts = Object.values(apptGroups).reduce((s, v) => s + v, 0) || 1;
    const apptColors = { pending: '#f59e0b', confirmed: '#10b981', completed: '#3b82f6', cancelled: '#ef4444' };
    document.getElementById('analytics-appt-chart').innerHTML = Object.entries(apptGroups).map(([status, count]) => {
      const pct = Math.round((count / totalAppts) * 100);
      return `<div class="flex items-center gap-3 text-sm">
        <div class="w-28 shrink-0 text-slate-600 capitalize">${status}</div>
        <div class="flex-1 bg-slate-100 rounded-full h-2 overflow-hidden">
          <div style="width:${pct}%;background:${apptColors[status] || '#6b7280'};height:100%;border-radius:999px"></div>
        </div>
        <div class="w-20 text-right font-medium tabular-nums">${count} <span class="text-slate-400 font-normal">(${pct}%)</span></div>
      </div>`;
    }).join('') || '<p class="text-sm text-slate-400">No appointment data.</p>';

    const rev = parseFloat(data.totalRevenue) || 0;
    document.getElementById('analytics-revenue-chart').innerHTML = `<div class="flex items-end gap-3 h-24">
      <div class="flex flex-col justify-end h-full flex-1">
        <div style="height:${Math.min(100, rev > 0 ? 80 : 20)}%;background:linear-gradient(180deg,#00C9A7,#1A7FFF);border-radius:4px 4px 0 0" title="$${rev.toFixed(0)}"></div>
      </div>
    </div>
    <p class="text-sm text-slate-600 mt-2 tabular-nums font-medium">Total: $${rev.toFixed(2)}</p>`;

    const roles = ['doctor', 'hospital', 'pharmacy', 'lab', 'staff', 'patient', 'admin'];
    document.getElementById('analytics-users-table').innerHTML = `<table class="w-full text-sm">
      <thead><tr class="border-b border-slate-100"><th class="text-left py-2 font-semibold text-slate-500 text-xs uppercase tracking-wide">Role</th><th class="text-right py-2 font-semibold text-slate-500 text-xs uppercase tracking-wide">Count</th></tr></thead>
      <tbody>${roles.map(r => `<tr class="border-b border-slate-50 hover:bg-slate-50 transition-colors">
        <td class="py-2.5 capitalize text-slate-700">${r}</td>
        <td class="py-2.5 text-right font-medium tabular-nums">${userMap[r] || 0}</td>
      </tr>`).join('')}</tbody>
    </table>`;
  } catch (e) {
    console.error(e);
    const el = document.getElementById('analytics-revenue-chart');
    if (el) el.innerHTML = `<p style="color:var(--error,#ef4444);font-size:13px">Failed to load analytics.</p>`;
  }
}

function exportAnalyticsCSV() {
  api.get('/admin/analytics').then(data => {
    const rows = [['Role', 'Users']];
    (data.users || []).forEach(u => rows.push([u.role, u.count]));
    rows.push([]);
    rows.push(['Status', 'Appointments']);
    (data.appointments || []).forEach(a => rows.push([a.status, a.count]));
    rows.push([]);
    rows.push(['Total Revenue', (parseFloat(data.totalRevenue) || 0).toFixed(2)]);
    const csv = rows.map(r => r.join(',')).join('\n');
    const a = document.createElement('a');
    a.href = 'data:text/csv;charset=utf-8,' + encodeURIComponent(csv);
    a.download = `medime-analytics-${new Date().toISOString().split('T')[0]}.csv`;
    a.click();
  }).catch(e => toast(e.message || 'Export failed', 'error'));
}

// ── Access Control ─────────────────────────────────────────────────
const ACM_TABS = ['overview', 'users', 'subscriptions', 'licenses', 'appointments', 'lab-orders', 'audit', 'analytics', 'settings'];

async function loadAccessControl() {
  const me = api.getUser();
  const container = document.getElementById('acm-container');
  if (!me) return;
  try {
    const data = await api.get('/admin/users?role=admin&limit=100');
    const admins = (data.users || []).filter(u => u.email !== me.email);
    if (admins.length === 0) {
      container.innerHTML = '<div class="px-6 py-10 text-center text-sm text-slate-400">No sub-admins found.</div>';
      return;
    }
    container.innerHTML = `<div class="overflow-x-auto"><table class="w-full text-sm">
      <thead><tr class="border-b border-slate-100 bg-slate-50">
        <th class="text-left px-6 py-3 text-xs font-semibold text-slate-500 uppercase tracking-wide">Admin</th>
        ${ACM_TABS.map(t => `<th class="px-3 py-3 text-xs font-semibold text-slate-500 uppercase tracking-wide text-center">${t.replace('-', ' ')}</th>`).join('')}
      </tr></thead>
      <tbody>${admins.map(u => {
        const perms = u.admin_permissions || {};
        return `<tr class="border-b border-slate-50 hover:bg-slate-50 transition-colors">
          <td class="px-6 py-3 font-medium text-slate-800">${htmlEscape(u.first_name) || ''} ${htmlEscape(u.last_name) || ''}<br><span class="text-xs text-slate-400 font-normal">${htmlEscape(u.email)}</span></td>
          ${ACM_TABS.map(t => `<td class="px-3 py-3 text-center"><input type="checkbox" ${perms[t] !== false ? 'checked' : ''} data-user-id="${u.id}" data-tab="${t}" class="w-4 h-4 accent-teal-600 cursor-pointer"></td>`).join('')}
        </tr>`;
      }).join('')}</tbody></table></div>`;
  } catch (e) { container.innerHTML = '<div class="px-6 py-10 text-center text-sm text-red-400">Failed to load permissions.</div>'; }
}

async function setPermission(userId, tab, enabled) {
  try {
    await api.put(`/admin/users/${userId}/permissions`, { tab, enabled });
  } catch (e) { toast(e.message || 'Failed to update permission', 'error'); }
}

// Delegated change — checkboxes are re-rendered on every loadAccessControl(),
// so one listener on the static container replaces per-input inline onchange.
document.getElementById('acm-container')?.addEventListener('change', (e) => {
  const cb = e.target.closest('input[type="checkbox"][data-user-id][data-tab]');
  if (cb) setPermission(cb.dataset.userId, cb.dataset.tab, cb.checked);
});

// ── Waitlist (super admin only) ────────────────────────────────────
let _waitlistEntries = [];

async function loadWaitlist() {
  const container = document.getElementById('waitlist-container');
  try {
    const data = await api.get('/waitlist');
    _waitlistEntries = data.entries || [];
    document.getElementById('waitlist-count').textContent = data.count ?? _waitlistEntries.length;
    if (_waitlistEntries.length === 0) {
      container.innerHTML = '<div class="px-6 py-10 text-center text-sm text-slate-400">No signups yet.</div>';
      return;
    }
    container.innerHTML = `<div class="overflow-x-auto"><table class="w-full text-sm">
      <thead><tr class="border-b border-slate-100 bg-slate-50">
        <th class="text-left px-6 py-3 text-xs font-semibold text-slate-500 uppercase tracking-wide">Email</th>
        <th class="text-left px-6 py-3 text-xs font-semibold text-slate-500 uppercase tracking-wide">Signed Up</th>
        <th class="text-center px-6 py-3 text-xs font-semibold text-slate-500 uppercase tracking-wide">Notified</th>
      </tr></thead>
      <tbody>${_waitlistEntries.map(e => `<tr class="border-b border-slate-50 hover:bg-slate-50 transition-colors">
        <td class="px-6 py-3 font-medium text-slate-800">${htmlEscape(e.email)}</td>
        <td class="px-6 py-3 text-slate-500">${e.subscribed_at ? new Date(e.subscribed_at).toLocaleString() : '—'}</td>
        <td class="px-6 py-3 text-center">${e.notified ? '<span class="text-emerald-600">✓</span>' : '<span class="text-slate-300">—</span>'}</td>
      </tr>`).join('')}</tbody></table></div>`;
  } catch (e) {
    container.innerHTML = `<div class="px-6 py-10 text-center text-sm text-red-400">${htmlEscape(e.message || 'Failed to load waitlist.')}</div>`;
  }
}

function exportWaitlistCSV() {
  if (!_waitlistEntries.length) { toast('Nothing to export.', 'error'); return; }
  const rows = [['Email', 'Subscribed At', 'Notified']];
  _waitlistEntries.forEach(e => rows.push([
    e.email,
    e.subscribed_at || '',
    e.notified ? 'yes' : 'no',
  ]));
  const csv = rows.map(r => r.map(c => `"${String(c).replace(/"/g, '""')}"`).join(',')).join('\n');
  const a = document.createElement('a');
  a.href = 'data:text/csv;charset=utf-8,' + encodeURIComponent(csv);
  a.download = `medime-waitlist-${new Date().toISOString().split('T')[0]}.csv`;
  a.click();
}

// ── Boot
const _me = api.getUser();
if (_me) {
  const ini = (_me.firstName || _me.email || 'A')[0].toUpperCase();
  document.getElementById('profile-initial').textContent = ini;
  document.getElementById('profile-name-display').textContent = (_me.firstName ? (_me.firstName + ' ' + (_me.lastName||'')).trim() : _me.email) || 'Admin';
  document.getElementById('profile-email-display').textContent = _me.email || '';
  if (_me.is_super_admin === true) {
    document.getElementById('profile-waitlist-btn')?.classList.remove('hidden');
  }
}
switchTab('overview');
loadAnalytics();

(function initLiveUpdates() {
  if (typeof io === 'undefined') return;
  const token = localStorage.getItem('access_token');
  if (!token) return;
  const socket = io({ auth: { token }, reconnectionAttempts: 5 });
  socket.on('new_appointment', () => loadAnalytics());
  socket.on('notification', () => loadAnalytics());
  socket.on('connect_error', () => {});
})();

// ── GDPR Account Deletion ───────────────────────────────────────────
let _gdprDeleteTargetId = null;

function confirmGdprDelete(userId, email) {
  _gdprDeleteTargetId = userId;
  document.getElementById('gdprDeleteModalEmail').textContent = email;
  document.getElementById('gdprDeleteModal').style.display = 'flex';
}

function closeGdprDeleteModal() {
  _gdprDeleteTargetId = null;
  document.getElementById('gdprDeleteModal').style.display = 'none';
}

async function executeGdprDelete() {
  if (!_gdprDeleteTargetId) return;
  const userId = _gdprDeleteTargetId;
  closeGdprDeleteModal();
  try {
    await api.del(`/admin/users/${userId}`);
    toast('Account permanently deleted (GDPR).', 'success');
    const row = document.querySelector(`tr[data-user-id="${userId}"]`);
    if (row) row.remove();
  } catch (err) {
    toast(err.message || 'Delete failed.', 'error');
  }
}

// ── Staff Management ───────────────────────────────────────────────
function renderAdminStaff(staffList) {
  const container = document.getElementById('udm-staff-list');
  const countEl = document.getElementById('udm-staff-count');
  countEl.textContent = `(${staffList.length})`;
  if (!staffList.length) {
    container.innerHTML = '<div style="padding:16px;text-align:center;font-size:13px;color:var(--text-secondary)">No staff members</div>';
    return;
  }
  container.innerHTML = staffList.map(s => `
    <div style="display:flex;align-items:center;justify-content:space-between;padding:8px 12px;border-bottom:1px solid var(--border);font-size:13px">
      <div>
        <span style="font-weight:500">${s.staff_name}</span>
        <span style="color:var(--text-secondary);margin-left:8px">${s.role_name}</span>
        ${!s.is_active ? '<span style="color:#ef4444;font-size:11px;margin-left:6px">Inactive</span>' : ''}
      </div>
      <button onclick="adminRemoveStaff('${s.id}')" style="font-size:11px;color:#ef4444;background:none;border:none;cursor:pointer;padding:2px 6px">Remove</button>
    </div>`).join('');
}

function adminOpenAddStaff() {
  document.getElementById('udm-staff-name').value = '';
  document.getElementById('udm-staff-email').value = '';
  document.getElementById('udm-staff-role').value = '';
  document.getElementById('udm-add-staff-form').classList.remove('hidden');
}

async function adminSubmitAddStaff() {
  if (!_currentUserId) return;
  const staffName = document.getElementById('udm-staff-name').value.trim();
  const staffEmail = document.getElementById('udm-staff-email').value.trim();
  const roleName = document.getElementById('udm-staff-role').value.trim();
  if (!staffName || !staffEmail || !roleName) { toast('Name, email, and role required', 'error'); return; }
  try {
    const res = await api.post('/admin/entity-staff', { entityUserId: _currentUserId, staffName, staffEmail, roleName, permissions: [] });
    document.getElementById('udm-add-staff-form').classList.add('hidden');
    toast(`Staff account created. Login details sent to ${staffEmail}.`);
    const data = await api.get(`/admin/entity-profile/${_currentUserId}`);
    renderAdminStaff(data.staff || []);
    toast('Staff member added');
  } catch (e) { toast(e.message || 'Failed to add staff', 'error'); }
}

async function adminRemoveStaff(staffId) {
  if (!confirm('Remove this staff member?')) return;
  try {
    await api.del(`/admin/entity-staff/${staffId}`);
    toast('Staff removed');
    const data = await api.get(`/admin/entity-profile/${_currentUserId}`);
    renderAdminStaff(data.staff || []);
  } catch (e) { toast(e.message || 'Failed to remove staff', 'error'); }
}


// Expose functions needed by inline HTML handlers
window.switchTab = switchTab;
window.loadUsers = loadUsers;
window.switchUserType = switchUserType;
window.openUserModal = openUserModal;
window.closeUserModal = closeUserModal;
window.udmToggleActive = udmToggleActive;
window.udmDisableMfa = udmDisableMfa;
window.udmShowResetForm = udmShowResetForm;
window.udmSendReset = udmSendReset;
window.udmDelete = udmDelete;
window.upgradeSub = upgradeSub;
window.setLicView = setLicView;
window.verifyLicense = verifyLicense;
window.setLabFilter = setLabFilter;
window.updateLabOrderStatus = updateLabOrderStatus;
window.openApptModal = openApptModal;
window.saveAppt = saveAppt;
window.toast = toast;
window.toggleProfileMenu = toggleProfileMenu;
window.saveSettingsAccount = saveSettingsAccount;
window.saveSettingsPassword = saveSettingsPassword;
window.settingsThemeToggle = settingsThemeToggle;
window.exportAnalyticsCSV = exportAnalyticsCSV;
window.setPermission = setPermission;
window.loadWaitlist = loadWaitlist;
window.exportWaitlistCSV = exportWaitlistCSV;
window.confirmGdprDelete = confirmGdprDelete;
window.closeGdprDeleteModal = closeGdprDeleteModal;
window.executeGdprDelete = executeGdprDelete;
window.adminOpenAddStaff = adminOpenAddStaff;
window.adminSubmitAddStaff = adminSubmitAddStaff;
window.adminRemoveStaff = adminRemoveStaff;

switchTab('overview');
