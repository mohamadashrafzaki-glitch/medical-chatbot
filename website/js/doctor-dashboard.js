if (!api.isLoggedIn()) { window.location.href = '/login'; }
else { const _u = api.getUser(); if (!_u || _u.role !== 'doctor') api.logout(); }

let allPatients = [];
let labDirectory = [];
let _apptTodayOnly = false;
const _staffCache = new Map();

async function loadSpecialties(currentSpec) {
  try {
    const specialties = await api.get('/doctors/specialties');
    const sel = document.getElementById('prof-spec');
    if (!sel) return;
    sel.innerHTML = '<option value="">Select specialization</option>' +
      specialties.map(s =>
        `<option value="${s}"${s === currentSpec ? ' selected' : ''}>${s}</option>`
      ).join('');
  } catch {
    // fallback: keep existing text input behavior by converting back
    const sel = document.getElementById('prof-spec');
    if (sel) sel.outerHTML = `<input id="prof-spec" class="input" type="text" value="${sel.value || ''}">`;
  }
}

function _apptSkeleton() {
  return Array.from({ length: 5 }, () => `
    <tr class="sk-row">
      <td><span class="sk sk-text" style="width:90px"></span></td>
      <td><span class="sk sk-text" style="width:70px"></span></td>
      <td><span class="sk sk-text" style="width:50px"></span></td>
      <td><span class="sk sk-text" style="width:80px"></span></td>
      <td><span class="sk sk-text" style="width:40px"></span></td>
      <td><span class="sk sk-text" style="width:60px"></span></td>
      <td><span class="sk sk-text" style="width:80px"></span></td>
    </tr>`).join('');
}

function _patientSkeleton() {
  return Array.from({ length: 4 }, () => `
    <tr class="sk-row">
      <td><span class="sk sk-text" style="width:100px"></span></td>
      <td><span class="sk sk-text" style="width:70px"></span></td>
      <td><span class="sk sk-text" style="width:24px"></span></td>
    </tr>`).join('');
}

document.querySelectorAll('.sidebar nav a[data-tab]').forEach(a => {
  a.addEventListener('click', (e) => {
    e.preventDefault();
    document.querySelectorAll('.sidebar nav a').forEach(l => l.classList.remove('active'));
    a.classList.add('active');
    document.querySelectorAll('main > section').forEach(s => s.style.display = 'none');
    document.getElementById(`tab-${a.dataset.tab}`).style.display = 'block';
    if (a.dataset.tab === 'prescriptions') loadPrescriptions();
    if (a.dataset.tab === 'referrals') loadLabReferrals();
    if (a.dataset.tab === 'results') loadLabResults();
    if (a.dataset.tab === 'followups') loadFollowups();
    if (a.dataset.tab === 'availability') loadAvailability();
    if (a.dataset.tab === 'staff') loadStaff();
  });
});

// ── Staff Management ──────────────────────────────────────────────────────────

async function loadStaff() {
  try {
    const rows = await api.get('/staff/team');
    const tbody = document.getElementById('staff-tbody');
    if (!rows.length) {
      tbody.innerHTML = '<tr><td colspan="6" style="text-align:center;padding:24px;color:var(--text-secondary)">No staff members yet</td></tr>';
      return;
    }
    rows.forEach(s => _staffCache.set(s.id, s));
    tbody.innerHTML = rows.map(s => `
      <tr>
        <td>${htmlEscape(s.staff_name)}</td>
        <td>${htmlEscape(s.staff_email || s.user_email) || '—'}</td>
        <td>${htmlEscape(s.role_name)}</td>
        <td style="font-size:12px">${htmlEscape((Array.isArray(s.permissions) ? s.permissions : JSON.parse(s.permissions || '[]')).join(', ')) || '—'}</td>
        <td>${s.is_active ? '<span style="color:var(--primary)">Active</span>' : '<span style="color:var(--danger,#ef4444)">Inactive</span>'}</td>
        <td>
          <button class="btn btn-sm" data-action="edit-staff" data-staff-id="${htmlEscape(s.id)}" style="font-size:12px;padding:2px 8px;margin-right:4px">Edit</button>
          ${s.is_active ? `<button class="btn btn-sm" data-action="remove-staff" data-staff-id="${htmlEscape(s.id)}" style="font-size:12px;padding:2px 8px;color:var(--danger,#ef4444)">Remove</button>` : ''}
        </td>
      </tr>`).join('');
  } catch (e) { console.error('loadStaff', e); }
}

// Delegated click — rows are re-rendered on every loadStaff(), so one
// listener on the static tbody replaces per-row inline onclick handlers.
document.getElementById('staff-tbody')?.addEventListener('click', (e) => {
  const btn = e.target.closest('button[data-action][data-staff-id]');
  if (!btn) return;
  if (btn.dataset.action === 'edit-staff') openEditStaff(btn.dataset.staffId);
  else if (btn.dataset.action === 'remove-staff') removeStaff(btn.dataset.staffId);
});

function openAddStaffModal() {
  document.getElementById('staff-name').value = '';
  document.getElementById('staff-email').value = '';
  document.getElementById('staff-role').value = '';
  document.getElementById('staff-notes').value = '';
  document.querySelectorAll('#staff-permissions input[type=checkbox]').forEach(c => c.checked = false);
  document.getElementById('add-staff-modal').style.display = 'flex';
}

async function submitAddStaff() {
  const staffName = document.getElementById('staff-name').value.trim();
  const staffEmail = document.getElementById('staff-email').value.trim();
  const roleName = document.getElementById('staff-role').value.trim();
  const notes = document.getElementById('staff-notes').value.trim();
  const permissions = [...document.querySelectorAll('#staff-permissions input[type=checkbox]:checked')].map(c => c.value);
  if (!staffName || !staffEmail || !roleName) { showToast('Name, email, and role are required', 'error'); return; }
  try {
    await api.post('/staff/team', { staffName, staffEmail, roleName, permissions, notes: notes || null });
    document.getElementById('add-staff-modal').style.display = 'none';
    showToast(`Staff account created. Login details sent to ${staffEmail}.`);
    loadStaff();
  } catch (e) { showToast(e.message || 'Failed to add staff', 'error'); }
}

async function removeStaff(staffId) {
  if (!confirm('Remove this staff member? Their account will be deactivated.')) return;
  try {
    await api.del(`/staff/team/${staffId}`);
    showToast('Staff member removed');
    loadStaff();
  } catch (e) { showToast(e.message || 'Failed to remove staff', 'error'); }
}


document.querySelectorAll('.tab').forEach(t => {
  t.addEventListener('click', () => {
    document.querySelectorAll('.tab').forEach(x => x.classList.remove('active'));
    t.classList.add('active');
    loadAppointments(t.dataset.status);
  });
});

async function loadProfile() {
  try {
    const info = await api.get('/doctors/me');
    const name = `Dr. ${info.first_name || ''} ${info.last_name || ''}`.trim();
    document.getElementById('doctor-name').textContent = name;
    document.getElementById('overview-welcome').textContent = `Welcome, ${name}`;
    document.getElementById('prof-first').value = info.first_name || '';
    document.getElementById('prof-last').value = info.last_name || '';
    document.getElementById('prof-email').value = info.email || '';
    document.getElementById('prof-phone').value = info.phone || '';
    document.getElementById('prof-bio').value = info.bio || '';
    await loadSpecialties(info.specialization || '');
    document.getElementById('prof-price').value = info.consultation_price || '';
    document.getElementById('prof-exp').value = info.experience_years || '';
    if (info.created_at) document.getElementById('prof-joined').textContent = formatDate(info.created_at);
    renderCRMSection(info.subscription_tier);
  } catch (e) { console.error('Failed to load profile', e); }
}

function renderCRMSection(tier) {
  const navCrm = document.getElementById('nav-crm');
  if (navCrm) navCrm.style.display = tier === 'premium' ? '' : 'none';
  const el = document.getElementById('crm-content');
  if (!el) return;
  if (tier !== 'premium') {
    el.innerHTML = `<div style="padding:24px;text-align:center;color:var(--text-secondary)">
      <h3 style="color:var(--secondary)">🔒 Premium Feature</h3>
      <p style="margin:12px 0">Upgrade to access the full CRM workspace — kanban pipeline, contacts, tasks, and analytics.</p>
      <a href="/dashboard/crm.html" class="btn btn-primary" style="display:inline-block;margin-top:8px">Open CRM</a>
    </div>`;
  } else {
    el.innerHTML = `<div style="padding:24px;text-align:center"><a href="/dashboard/crm.html" class="btn btn-primary">Open CRM Workspace →</a></div>`;
  }
}

function toggleApptToday(btn) {
  _apptTodayOnly = !_apptTodayOnly;
  if (btn) btn.classList.toggle('active', _apptTodayOnly);
  const status = document.querySelector('#tab-appointments .tab.active')?.dataset.status || '';
  loadAppointments(status, true);
}

async function refreshAppointments(btn) {
  const status = document.querySelector('#tab-appointments .tab.active')?.dataset.status || '';
  const label = btn ? btn.textContent : null;
  if (btn) { btn.disabled = true; btn.textContent = 'Refreshing…'; }
  try {
    await loadAppointments(status, true);
    if (typeof showToast === 'function') showToast('Appointments updated', 'success');
  } finally {
    if (btn) { btn.disabled = false; btn.textContent = label; }
  }
}

async function loadAppointments(status = '', bust = false) {
  document.getElementById('appts-tbody').innerHTML = _apptSkeleton();
  document.getElementById('patients-tbody').innerHTML = _patientSkeleton();
  try {
    const params = [];
    if (status) params.push(`status=${status}`);
    if (_apptTodayOnly) {
      const d = new Date();
      const todayISO = `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
      params.push(`from=${todayISO}`, `to=${todayISO}`);
    }
    const q = params.length ? `?${params.join('&')}` : '';
    const data = await api.get(`/appointments${q}`, { bust });
    const today = new Date().toISOString().split('T')[0];
    const todayAppts = data.filter(a => a.appointment_date?.startsWith(today));

    document.getElementById('stat-today').textContent = todayAppts.length;
    document.getElementById('stat-completed').textContent = data.filter(a => a.status === 'completed').length;
    document.getElementById('stat-pending').textContent = data.filter(a => a.status === 'pending' || a.status === 'confirmed').length;

    const seen = new Set();
    allPatients = data.reduce((acc, a) => {
      if (a.patient_id && !seen.has(a.patient_id)) {
        seen.add(a.patient_id);
        acc.push({ id: a.patient_id, name: `${a.patient_first || ''} ${a.patient_last || ''}`.trim() });
      }
      return acc;
    }, []);

    const patientMap = {};
    data.forEach(a => {
      if (!a.patient_id) return;
      if (!patientMap[a.patient_id]) patientMap[a.patient_id] = { name: `${a.patient_first || ''} ${a.patient_last || ''}`, dates: [], count: 0 };
      patientMap[a.patient_id].dates.push(a.appointment_date);
      patientMap[a.patient_id].count++;
    });
    document.getElementById('patients-tbody').innerHTML = Object.values(patientMap).length === 0
      ? '<tr><td colspan="3" style="text-align:center;padding:24px;color:var(--text-secondary)">No patients yet.</td></tr>'
      : Object.values(patientMap).map(p => {
          const latest = p.dates.sort().reverse()[0];
          return `<tr><td><strong>${htmlEscape(p.name)}</strong></td><td>${latest ? formatDate(latest) : '—'}</td><td>${p.count}</td></tr>`;
        }).join('');

    const tbody = document.getElementById('appts-tbody');
    tbody.innerHTML = data.map(a => {
      const actions = [];
      const idAttr = htmlEscape(String(a.id));
      const nameAttr = htmlEscape(`${a.patient_first || ''} ${a.patient_last || ''}`.trim());
      if (a.status === 'pending') {
        actions.push(`<button class="btn btn-sm btn-primary" data-action="confirm" data-appt-id="${idAttr}">Confirm</button>`);
      }
      if (a.status === 'confirmed') {
        actions.push(`<button class="btn btn-sm btn-primary" data-action="complete" data-appt-id="${idAttr}" data-patient-name="${nameAttr}" data-patient-id="${htmlEscape(String(a.patient_id))}" onclick="openCompleteVisitModal('${idAttr}','${nameAttr}','${htmlEscape(String(a.patient_id))}')">Complete</button>`);
        const profileUnlocked = a.patient_joined_at || !a.require_join_now;
        if (profileUnlocked) {
          actions.push(`<button class="btn btn-sm btn-outline" data-action="view-profile" data-appt-id="${idAttr}" data-patient-name="${nameAttr}" data-patient-id="${htmlEscape(String(a.patient_id))}" onclick="openPatientProfileModal('${idAttr}','${nameAttr}','${htmlEscape(String(a.patient_id))}')">View Profile</button>`);
        } else {
          actions.push(`<button class="btn btn-sm btn-outline" disabled title="Waiting for patient to join" style="opacity:0.45;cursor:not-allowed">View Profile</button>`);
        }
      }
      if (a.status === 'completed') {
        actions.push(`<button class="btn btn-sm btn-outline" data-action="view-profile" data-appt-id="${idAttr}" data-patient-name="${nameAttr}" data-patient-id="${htmlEscape(String(a.patient_id))}" onclick="openPatientProfileModal('${idAttr}','${nameAttr}','${htmlEscape(String(a.patient_id))}')">View Profile</button>`);
      }
      if (a.status !== 'cancelled' && a.status !== 'completed') {
        actions.push(`<button class="btn btn-sm btn-outline" data-action="cancel" data-appt-id="${idAttr}">Cancel</button>`);
      }
      if (a.patient_id && a.chat_session_id) {
        actions.push(`<button class="btn btn-sm btn-outline" data-action="summaries" data-appt-id="${idAttr}" data-patient-id="${htmlEscape(String(a.patient_id))}" data-patient-name="${nameAttr}">Chat Summaries</button>`);
      }
      const needsTime = !a.start_time;
      if (needsTime && a.status !== 'cancelled' && a.status !== 'completed') {
        actions.push(`<button class="btn btn-sm btn-outline" data-action="set-time" data-appt-id="${idAttr}" data-appt-date="${htmlEscape(String(a.appointment_date || ''))}">Set time</button>`);
      }
      const timeCell = needsTime
        ? '<span style="color:var(--text-secondary)">Time TBD</span>'
        : `<span style="font-variant-numeric:tabular-nums">${formatTime(a.start_time)}</span>`;
      return `<tr>
        <td>${htmlEscape(a.patient_first) || ''} ${htmlEscape(a.patient_last) || ''}</td>
        <td>${formatDate(a.appointment_date)}</td>
        <td>${timeCell}</td>
        <td>${a.appointment_type && a.appointment_type !== 'null' ? htmlEscape(a.appointment_type) : 'Consultation'}</td>
        <td>${a.consultation_fee ? '$' + parseFloat(a.consultation_fee).toFixed(2) : '—'}</td>
        <td><span class="status-badge badge badge-${a.status === 'confirmed' ? 'success' : a.status === 'pending' ? 'warning' : a.status === 'completed' ? 'info' : 'error'}">${htmlEscape(a.status)}</span></td>
        <td><div style="display:flex;gap:6px;flex-wrap:wrap">${actions.join('')}</div></td>
      </tr>`;
    }).join('');

    document.getElementById('today-schedule').innerHTML = todayAppts.length
      ? todayAppts.map(a => `<p style="padding:8px 0;border-bottom:1px solid var(--border)"><strong>${formatTime(a.start_time)}</strong> — ${htmlEscape(a.patient_first) || ''} ${htmlEscape(a.patient_last) || ''} (${htmlEscape(a.appointment_type) || 'Consultation'}) <span class="badge badge-${a.status === 'confirmed' ? 'success' : 'warning'}" style="font-size:10px">${htmlEscape(a.status)}</span></p>`).join('')
      : '<p style="color:var(--text-secondary)">No appointments today.</p>';
  } catch (e) { console.error(e); }
}

// Delegated click — appointment rows are re-rendered on every loadAppointments(),
// so one listener on the static tbody replaces per-row inline onclick handlers
// (XSS hardening: no API data flows into inline JS strings).
document.getElementById('appts-tbody')?.addEventListener('click', (e) => {
  const btn = e.target.closest('button[data-action]');
  if (!btn || btn.disabled) return;
  const { action, apptId, patientId, patientName, apptDate } = btn.dataset;
  if (action === 'confirm') updateApptStatus(btn, apptId, 'confirmed');
  else if (action === 'complete') openCompleteVisitModal(apptId, patientName || '', patientId || '');
  else if (action === 'view-profile') openPatientProfileModal(apptId, patientName || '', patientId || '');
  else if (action === 'cancel') cancelAppt(apptId);
  else if (action === 'summaries') openSummariesModal(patientId, patientName || '', apptId);
  else if (action === 'set-time') openSetTimeModal(apptId, apptDate || '');
});

// Set-time modal for materialized Follow-up appointments (start_time null).
// PUT /api/appointments/:id/set-time { startTime, appointmentDate } — auth doctor/staff.
function openSetTimeModal(id, apptDate) {
  document.getElementById('_set-time-modal')?.remove();
  const dateVal = htmlEscape(String(apptDate || '').split('T')[0]);
  const ov = document.createElement('div');
  ov.id = '_set-time-modal';
  ov.className = 'modal-overlay show';
  ov.innerHTML = `<div class="modal" style="max-width:420px;width:100%">
      <div class="modal-header"><h3>Set Appointment Time</h3>
        <button class="modal-close" type="button" aria-label="Close">&times;</button></div>
      <div class="form-group">
        <label for="_st-date">Date</label>
        <input id="_st-date" class="input" type="date" value="${dateVal}" style="font-variant-numeric:tabular-nums">
      </div>
      <div class="form-group">
        <label for="_st-time">Time</label>
        <input id="_st-time" class="input" type="time" style="font-variant-numeric:tabular-nums">
      </div>
      <div style="display:flex;gap:12px;margin-top:8px">
        <button class="btn btn-outline" style="flex:1" type="button" id="_st-cancel">Cancel</button>
        <button class="btn btn-primary" style="flex:1" type="button" id="_st-save">Save Time</button>
      </div>
    </div>`;
  const close = () => ov.remove();
  ov.addEventListener('click', e => { if (e.target === ov) close(); });
  ov.querySelector('.modal-close').addEventListener('click', close);
  ov.querySelector('#_st-cancel').addEventListener('click', close);
  ov.querySelector('#_st-save').addEventListener('click', () => submitSetTime(id, ov));
  document.body.appendChild(ov);
}

async function submitSetTime(id, ov) {
  const startTime = ov.querySelector('#_st-time').value;
  const appointmentDate = ov.querySelector('#_st-date').value;
  if (!startTime) { showToast('Please pick a time', 'error'); return; }
  const saveBtn = ov.querySelector('#_st-save');
  saveBtn.disabled = true;
  try {
    const body = { startTime };
    if (appointmentDate) body.appointmentDate = appointmentDate;
    await api.put(`/appointments/${id}/set-time`, body);
    ov.remove();
    const status = document.querySelector('#tab-appointments .tab.active')?.dataset.status || '';
    await loadAppointments(status, true);
    showToast('Appointment time set', 'success');
  } catch (e) {
    saveBtn.disabled = false;
    const msg = (e && e.message) || '';
    if (/booked|taken|slot|conflict|already/i.test(msg)) showToast('That time slot is already booked', 'error');
    else showToast(msg || 'Failed to set time', 'error');
  }
}

async function updateApptStatus(btn, id, status) {
  const tr = btn.closest('tr');
  const badge = tr ? tr.querySelector('.status-badge') : null;
  let prevClass, prevText;
  if (badge) {
    prevClass = badge.className;
    prevText = badge.textContent.trim();
    const cls = status === 'confirmed' ? 'badge-success' : status === 'completed' ? 'badge-info' : 'badge-error';
    badge.className = `status-badge badge ${cls}`;
    badge.textContent = status;
  }
  btn.disabled = true;
  try {
    await api.put(`/appointments/${id}/status`, { status });
    loadAppointments();
    showToast(`Appointment ${status}`);
  } catch (e) {
    if (badge) { badge.className = prevClass; badge.textContent = prevText; }
    btn.disabled = false;
    showToast(e.message || 'Failed to update appointment', 'error');
  }
}

async function cancelAppt(id) {
  try {
    await api.put(`/appointments/${id}/cancel`);
    loadAppointments();
    showToast('Appointment cancelled');
  } catch (e) { showToast(e.message || 'Failed to cancel appointment', 'error'); }
}

async function loadPrescriptions() {
  try {
    const data = await api.get('/reports/prescriptions');
    const el = document.getElementById('rx-list');
    el.innerHTML = data.length === 0
      ? '<p style="color:var(--text-secondary);padding:24px">No prescriptions yet.</p>'
      : data.map(rx => {
          const status = rx.status || 'active';
          const rxDate = rx.prescribed_at || rx.created_at;
          const dateLabel = rxDate ? new Date(rxDate).toLocaleDateString() : '';
          const name = `${htmlEscape(rx.patient_first || rx.first_name)} ${htmlEscape(rx.patient_last || rx.last_name)}`.trim() || 'Patient';
          const meds = (rx.items || []).filter(Boolean)
            .map(i => `${htmlEscape(i.medication_name)}${i.dosage ? ` ${htmlEscape(i.dosage)}` : ''}`).join(' · ');
          return `<div class="rx-row" data-rx='${htmlEscape(JSON.stringify(rx.items || []))}'
            style="border-bottom:1px solid var(--border);padding:16px;cursor:pointer">
          <div style="display:flex;justify-content:space-between;align-items:start">
            <div>
              <strong>${name}</strong>
              <span style="font-size:12px;color:var(--text-secondary);margin-left:8px">${dateLabel}</span>
            </div>
            <span class="badge badge-${status === 'active' ? 'success' : 'info'}">${htmlEscape(status)}</span>
          </div>
          <p style="margin:6px 0;font-size:13px;color:var(--text-secondary)"><em>${htmlEscape(rx.diagnosis)}</em></p>
          ${meds ? `<p style="font-size:12px;color:var(--text-secondary)">${meds}</p>` : ''}
        </div>`; }).join('');
    el.querySelectorAll('.rx-row').forEach(row => {
      row.addEventListener('click', () => {
        let items = [];
        try { items = JSON.parse(row.dataset.rx || '[]'); } catch (_) {}
        const body = items.length
          ? items.filter(Boolean).map(i => `<div style="padding:8px 0;border-bottom:1px solid var(--border)">
              <strong>${htmlEscape(i.medication_name)}</strong>${i.dosage ? ` — ${htmlEscape(i.dosage)}` : ''}
              ${i.frequency ? `<br><span style="font-size:12px;color:var(--text-secondary)">${htmlEscape(i.frequency)}${i.duration ? ` · ${htmlEscape(i.duration)}` : ''}</span>` : ''}
              ${i.instructions ? `<br><span style="font-size:12px;color:var(--text-secondary)">${htmlEscape(i.instructions)}</span>` : ''}
            </div>`).join('')
          : '<p style="color:var(--text-secondary)">No medication items recorded.</p>';
        document.getElementById('_rx-detail')?.remove();
        const ov = document.createElement('div');
        ov.id = '_rx-detail';
        ov.className = 'modal-overlay show';
        ov.innerHTML = `<div class="modal" style="max-width:480px;width:100%">
            <div class="modal-header"><h3>Prescription Items</h3>
              <button class="modal-close" type="button" aria-label="Close">&times;</button></div>
            <div>${body}</div>
          </div>`;
        const close = () => ov.remove();
        ov.addEventListener('click', e => { if (e.target === ov) close(); });
        ov.querySelector('.modal-close').addEventListener('click', close);
        document.body.appendChild(ov);
      });
    });
  } catch (e) { console.error(e); }
}

async function loadLabReferrals() {
  try {
    const data = await api.get('/lab/doctor-referrals');
    document.getElementById('referrals-tbody').innerHTML = data.length === 0
      ? '<tr><td colspan="5" style="text-align:center;padding:24px;color:var(--text-secondary)">No lab referrals yet.</td></tr>'
      : data.map(r => `<tr>
          <td><strong>${htmlEscape(r.order_number)}</strong></td>
          <td>${htmlEscape(r.patient_first) || ''} ${htmlEscape(r.patient_last) || ''}</td>
          <td>${htmlEscape(r.lab_name)}${r.lab_city ? ` (${htmlEscape(r.lab_city)})` : ''}</td>
          <td style="font-size:12px">${htmlEscape((r.tests || []).join(', ')) || '—'}</td>
          <td><span class="badge badge-${r.status === 'results_ready' ? 'success' : r.status === 'pending' ? 'warning' : 'info'}">${htmlEscape(r.status)}</span></td>
        </tr>`).join('');
  } catch (e) { console.error(e); }
}

async function loadFollowups() {
  const tbody = document.getElementById('followups-tbody');
  if (!tbody) return;
  try {
    const data = await api.get('/followups?scope=doctor');
    const list = data.followups || data || [];
    if (!Array.isArray(list) || list.length === 0) {
      tbody.innerHTML = '<tr><td colspan="3" style="text-align:center;padding:24px;color:var(--text-secondary)">No follow-ups scheduled</td></tr>';
      return;
    }
    tbody.innerHTML = list.map(f => {
      const patient = `${htmlEscape(f.first_name) || ''} ${htmlEscape(f.last_name) || ''}`.trim() || '—';
      return `<tr>
        <td>${patient}</td>
        <td style="font-variant-numeric:tabular-nums">${formatDate(f.fire_at)}</td>
        <td>${htmlEscape(f.appointment_id) || '—'}</td>
      </tr>`;
    }).join('');
  } catch (e) {
    console.error('loadFollowups', e);
    tbody.innerHTML = '<tr><td colspan="3" style="text-align:center;padding:24px;color:var(--danger,#ef4444)">Could not load follow-ups — try again</td></tr>';
  }
}

async function ensureLabDirectory() {
  if (labDirectory.length === 0) {
    try {
      const data = await api.get('/lab/directory');
      labDirectory = data.items || data || [];
    } catch (_) {}
  }
  return labDirectory;
}

function labOptionsHtml(placeholder) {
  return `<option value="">${placeholder}</option>` +
    labDirectory.map(l => `<option value="${htmlEscape(l.id)}">${htmlEscape(l.name)}${l.city ? ` (${htmlEscape(l.city)})` : ''}</option>`).join('');
}

function _labLabel(l) {
  return `${l.name || ''}${l.city ? ` (${l.city})` : ''}`.trim();
}

// Lightweight vanilla searchable lab combobox.
// Mounts into `containerId`; keeps a hidden <input id=hiddenId> holding the
// selected lab id so existing readers (#cv-lab-dest.value / #rx-lab.value) keep working.
function initLabCombobox(containerId, hiddenId, placeholder) {
  const container = document.getElementById(containerId);
  if (!container) return;
  container.innerHTML =
    `<div class="combobox">
       <input type="hidden" id="${hiddenId}">
       <input type="text" class="input combobox-input" id="${hiddenId}-search"
              placeholder="${htmlEscape(placeholder)}" autocomplete="off" role="combobox"
              aria-expanded="false" aria-autocomplete="list">
       <div class="combobox-list" id="${hiddenId}-list" role="listbox" style="display:none"></div>
     </div>`;
  const hidden = document.getElementById(hiddenId);
  const search = document.getElementById(`${hiddenId}-search`);
  const list = document.getElementById(`${hiddenId}-list`);
  let debounce;

  const render = (query) => {
    const q = query.trim().toLowerCase();
    const matches = labDirectory.filter(l =>
      _labLabel(l).toLowerCase().includes(q));
    list.innerHTML =
      `<div class="combobox-item" data-id="" role="option">${htmlEscape(placeholder)}</div>` +
      (matches.length
        ? matches.map(l =>
            `<div class="combobox-item" data-id="${htmlEscape(l.id)}" role="option">${htmlEscape(_labLabel(l))}</div>`).join('')
        : '<div class="combobox-empty">No labs match</div>');
  };
  const open = () => { render(''); list.style.display = 'block'; search.setAttribute('aria-expanded', 'true'); };
  const close = () => { list.style.display = 'none'; search.setAttribute('aria-expanded', 'false'); };

  search.addEventListener('focus', open);
  search.addEventListener('input', () => {
    hidden.value = '';
    clearTimeout(debounce);
    debounce = setTimeout(() => { render(search.value); list.style.display = 'block'; search.setAttribute('aria-expanded', 'true'); }, 150);
  });
  list.addEventListener('mousedown', (e) => {
    const item = e.target.closest('.combobox-item');
    if (!item) return;
    e.preventDefault();
    hidden.value = item.dataset.id || '';
    search.value = item.dataset.id ? item.textContent : '';
    close();
  });
  search.addEventListener('blur', () => setTimeout(close, 120));
}

async function showPrescriptionModal() {
  await ensureLabDirectory();
  if (allPatients.length === 0) {
    try {
      const appts = await api.get('/appointments');
      const seen = new Set();
      allPatients = appts.reduce((acc, a) => {
        if (a.patient_id && !seen.has(a.patient_id)) {
          seen.add(a.patient_id);
          acc.push({ id: a.patient_id, name: `${a.patient_first || ''} ${a.patient_last || ''}`.trim() });
        }
        return acc;
      }, []);
    } catch (_) {}
  }

  document.getElementById('rx-patient').innerHTML = allPatients.length > 0
    ? `<option value="">— Select Patient —</option>${allPatients.map(p => `<option value="${htmlEscape(p.id)}">${htmlEscape(p.name)}</option>`).join('')}`
    : `<option value="">No patients found</option>`;

  initLabCombobox('rx-lab-combobox', 'rx-lab', '— Choose Lab Later —');

  document.getElementById('rx-modal').classList.add('show');
}

function hideModal() {
  document.getElementById('rx-modal').classList.remove('show');
  document.getElementById('rx-referral-section').style.display = 'none';
  document.getElementById('rx-referral-toggle').checked = false;
  document.getElementById('rx-patient').value = '';
  document.getElementById('rx-diagnosis').value = '';
  if (window.rxMedBuilder) window.rxMedBuilder.reset();
  document.getElementById('rx-tests').value = '';
}

async function submitPrescription() {
  const patientId = document.getElementById('rx-patient').value;
  const diagnosis = document.getElementById('rx-diagnosis').value.trim();
  if (!patientId) { showToast('Select a patient', 'error'); return; }
  if (!diagnosis) { showToast('Diagnosis is required', 'error'); return; }

  const medications = window.rxMedBuilder ? window.rxMedBuilder.getMedications() : null;
  if (!medications) { showToast('Fix medication errors before submitting', 'error'); return; }
  if (medications.length === 0) { showToast('Add at least one medication', 'error'); return; }

  const btn = document.querySelector('#rx-modal .btn-primary');
  btn.disabled = true;
  try {
    await api.post('/reports/prescriptions', { patientId, diagnosis, medications });

    const addReferral = document.getElementById('rx-referral-toggle').checked;
    const labId = document.getElementById('rx-lab').value;
    const testsRaw = document.getElementById('rx-tests').value.trim();

    if (addReferral && labId && testsRaw) {
      const tests = testsRaw.split(',').map(t => t.trim()).filter(Boolean);
      try {
        await api.post('/appointments/refer-lab', { patientId, labId, tests, reason: diagnosis });
        showToast('Prescription + lab referral created');
      } catch (_) {
        showToast('Prescription created (lab referral failed — add it separately)', 'error');
      }
    } else if (addReferral && !labId) {
      showToast('Prescription created — select a lab to add the referral');
    } else {
      showToast('Prescription created');
    }

    hideModal();
    loadPrescriptions();
  } catch (e) {
    showToast(e.message || 'Failed to create prescription', 'error');
  } finally { btn.disabled = false; }
}

async function saveProfile() {
  const btn = document.getElementById('prof-save-btn');
  btn.disabled = true;
  try {
    await api.put('/doctors/me', {
      firstName: document.getElementById('prof-first').value.trim(),
      lastName: document.getElementById('prof-last').value.trim(),
      phone: document.getElementById('prof-phone').value.trim(),
      bio: document.getElementById('prof-bio').value.trim(),
      specialization: document.getElementById('prof-spec').value.trim(),
      consultationPrice: parseFloat(document.getElementById('prof-price').value) || undefined,
      experienceYears: parseInt(document.getElementById('prof-exp').value) || undefined,
    });
    const name = `Dr. ${document.getElementById('prof-first').value.trim()} ${document.getElementById('prof-last').value.trim()}`.trim();
    document.getElementById('doctor-name').textContent = name;
    document.getElementById('overview-welcome').textContent = `Welcome, ${name}`;
    showToast('Profile saved');
  } catch (e) { showToast(e.message || 'Failed to save', 'error'); }
  finally { btn.disabled = false; }
}

let _cvApptId = null;
let _cvPatientId = null;

function openCompleteVisitModal(apptId, patientName, patientId) {
  _cvApptId = apptId;
  _cvPatientId = patientId || null;
  document.getElementById('cv-patient-label').textContent = `Patient: ${patientName.trim()}`;
  document.getElementById('cv-diagnosis').value = '';
  document.getElementById('cv-notes').value = '';
  ['none','followup','lab','medication'].forEach(k => {
    const cb = document.getElementById(`cv-cb-${k}`);
    if (cb) cb.checked = k === 'none';
  });
  _cvUpdateSections();
  _cvUpdateStyles();
  // Always (re)init the medication builder so it's ready when the section becomes visible
  window.cvMedBuilder = new MedicationBuilder('cv-med-builder');
  const today = new Date();
  const max = new Date(today); max.setDate(max.getDate() + 365);
  const toISO = d => d.toISOString().split('T')[0];
  document.getElementById('cv-followup-date').min = toISO(today);
  document.getElementById('cv-followup-date').max = toISO(max);
  document.getElementById('cv-followup-date').value = toISO(new Date(today.setDate(today.getDate() + 7)));
  populateCvLabDest();
  document.getElementById('complete-visit-modal').classList.add('show');
}

let _cvRefIdx = 0;

// Render the repeatable referral rows; called on modal open. Resets to one row.
async function populateCvLabDest() {
  const wrap = document.getElementById('cv-referrals');
  if (!wrap) return;
  await ensureLabDirectory();
  _cvRefIdx = 0;
  wrap.innerHTML = '';
  cvAddReferralRow();
}

// Append one referral row (type select + searchable lab combobox + tests + remove).
function cvAddReferralRow() {
  const wrap = document.getElementById('cv-referrals');
  if (!wrap) return;
  const idx = _cvRefIdx++;
  const row = document.createElement('div');
  row.className = 'cv-ref-row';
  row.dataset.refIdx = String(idx);
  row.style.cssText = 'border:1px solid var(--border);border-radius:10px;padding:12px;margin-bottom:12px;background:var(--surface)';
  row.innerHTML =
    `<div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:10px">
       <span style="font-size:12px;font-weight:700;color:var(--text-secondary)">Referral</span>
       <button type="button" class="cv-ref-remove" aria-label="Remove referral"
               onclick="cvRemoveReferralRow(${idx})"
               style="background:none;border:none;cursor:pointer;font-size:18px;line-height:1;color:var(--text-secondary)">×</button>
     </div>
     <div class="form-group" style="margin-bottom:12px">
       <label>Referral Type</label>
       <select class="input cv-ref-type" aria-label="Referral type">
         <option value="lab">Blood / Urine Lab</option>
         <option value="xray">X-Ray / Imaging</option>
         <option value="mri">MRI / CT Scan</option>
         <option value="other">Other Diagnostic</option>
       </select>
     </div>
     <div class="form-group" style="margin-bottom:12px">
       <label>Send to lab (optional)</label>
       <div id="cv-ref-combobox-${idx}"></div>
     </div>
     <div class="form-group" style="margin:0">
       <label>Tests / Requested Studies</label>
       <input class="input cv-ref-tests" type="text" placeholder="e.g. CBC, Lipid Panel, Chest X-Ray">
     </div>`;
  wrap.appendChild(row);
  initLabCombobox(`cv-ref-combobox-${idx}`, `cv-ref-dest-${idx}`, '— Let patient choose later —');
  _cvUpdateRemoveButtons();
}

function cvRemoveReferralRow(idx) {
  const wrap = document.getElementById('cv-referrals');
  if (!wrap) return;
  const rows = wrap.querySelectorAll('.cv-ref-row');
  if (rows.length <= 1) return; // always keep at least one row
  const row = wrap.querySelector(`.cv-ref-row[data-ref-idx="${idx}"]`);
  if (row) row.remove();
  _cvUpdateRemoveButtons();
}

// Hide the remove (×) control when only a single row remains.
function _cvUpdateRemoveButtons() {
  const wrap = document.getElementById('cv-referrals');
  if (!wrap) return;
  const rows = wrap.querySelectorAll('.cv-ref-row');
  rows.forEach(r => {
    const btn = r.querySelector('.cv-ref-remove');
    if (btn) btn.style.visibility = rows.length <= 1 ? 'hidden' : 'visible';
  });
}

function hideCompleteVisitModal() {
  document.getElementById('complete-visit-modal').classList.remove('show');
  _cvApptId = null;
  _cvPatientId = null;
}

function cvCheckChange(val, checked) {
  if (val === 'none' && checked) {
    ['followup','lab','medication'].forEach(k => {
      const cb = document.getElementById(`cv-cb-${k}`);
      if (cb) cb.checked = false;
    });
  } else if (val !== 'none' && checked) {
    const noneCb = document.getElementById('cv-cb-none');
    if (noneCb) noneCb.checked = false;
  }
  _cvUpdateSections();
  _cvUpdateStyles();
}

function _cvUpdateSections() {
  const followupChecked = document.getElementById('cv-cb-followup')?.checked;
  const labChecked = document.getElementById('cv-cb-lab')?.checked;
  const medChecked = document.getElementById('cv-cb-medication')?.checked;
  document.getElementById('cv-followup-section').style.display = followupChecked ? 'block' : 'none';
  document.getElementById('cv-lab-section').style.display = labChecked ? 'block' : 'none';
  document.getElementById('cv-medication-section').style.display = medChecked ? 'block' : 'none';
}

function _cvUpdateStyles() {
  ['none','followup','lab','medication'].forEach(k => {
    const el = document.getElementById(`cv-opt-${k}`);
    const cb = document.getElementById(`cv-cb-${k}`);
    if (el && cb) el.style.borderColor = cb.checked ? 'var(--primary)' : 'var(--border)';
  });
}

// Derive a human-readable duration string from a MedicationBuilder payload row.
function _cvMedDuration(m) {
  if (!m) return '';
  if (m.duration_type === 'days' && m.duration_days)  return `${m.duration_days} days`;
  if (m.duration_type === 'untilDate' && m.duration_date) return `Until ${m.duration_date}`;
  return 'Ongoing';
}

async function submitCompleteVisit() {
  if (!_cvApptId) return;
  const diagnosis = document.getElementById('cv-diagnosis').value.trim();
  const notes = document.getElementById('cv-notes').value.trim();
  const checkedActions = ['followup','lab','medication','none']
    .filter(k => document.getElementById(`cv-cb-${k}`)?.checked);
  const nextAction = checkedActions.find(k => k !== 'medication') || 'none';
  const prescribeMedication = checkedActions.includes('medication');
  if (!diagnosis) { showToast('Diagnosis is required', 'error'); return; }
  const payload = { diagnosis, referralNotes: notes, nextAction, prescribeMedication };
  if (nextAction === 'followup') {
    payload.followupDate = document.getElementById('cv-followup-date').value;
  }
  if (nextAction === 'lab') {
    const referrals = [];
    document.querySelectorAll('#cv-referrals .cv-ref-row').forEach(row => {
      const idx = row.dataset.refIdx;
      const type = row.querySelector('.cv-ref-type')?.value || 'lab';
      const labId = document.getElementById(`cv-ref-dest-${idx}`)?.value || null;
      const tests = (row.querySelector('.cv-ref-tests')?.value || '').trim()
        .split(',').map(s => s.trim()).filter(Boolean);
      // Skip fully-empty rows (no lab chosen and no tests entered).
      if (!labId && tests.length === 0) return;
      referrals.push({ type, labId, tests, labType: type });
    });
    if (referrals.length === 0) { showToast('Add at least one lab referral (tests or destination)', 'error'); return; }
    payload.referrals = referrals;
  }
  let medications = [];
  if (prescribeMedication) {
    medications = window.cvMedBuilder ? window.cvMedBuilder.getMedications() : null;
    if (!medications) { showToast('Fix medication errors before completing visit', 'error'); return; }
    if (medications.length === 0) { showToast('Add at least one medication', 'error'); return; }
    // Persist the prescription via complete-visit. Backend expects:
    //   medications: [{ name, dosage, frequency, duration, instructions, price }]
    // price is REQUIRED and must be a number; the builder now supplies a
    // per-med price + instructions input so non-zero prices flow through.
    payload.medications = medications
      .filter(m => m && (m.name || '').trim())
      .map(m => ({
        name:         (m.name || '').trim(),
        dosage:       m.dosage || '',
        frequency:    m.frequency || '',
        duration:     _cvMedDuration(m),
        instructions: (m.instructions || '').trim(),
        price:        (parseFloat(m.price) || 0),
      }));
  }
  const btn = document.getElementById('cv-submit-btn');
  btn.disabled = true; btn.textContent = 'Saving…';
  try {
    // complete-visit now persists the prescription itself (prescriptions +
    // prescription_items + patient medications row + a single medical_histories
    // 'prescription' event). The old POST /reports/prescriptions here duplicated
    // all of that — removed to avoid a double prescription + double timeline event.
    await api.put(`/appointments/${_cvApptId}/complete-visit`, payload);
    hideCompleteVisitModal();
    const extras = [];
    if (nextAction === 'followup') extras.push('follow-up scheduled');
    if (nextAction === 'lab') {
      const n = payload.referrals ? payload.referrals.length : 0;
      extras.push(n > 1 ? `${n} referrals created` : 'lab referral created');
    }
    if (prescribeMedication) extras.push('prescription created');
    showToast('Visit completed' + (extras.length ? ' — ' + extras.join(', ') : ''));
    loadAppointments();
  } catch (e) {
    showToast(e.message || 'Failed to complete visit', 'error');
  } finally { btn.disabled = false; btn.textContent = 'Complete Visit'; }
}

// ── Chat Summaries ──────────────────────────────────────────────────────────
function _summaryCard(s) {
  const title = htmlEscape(s.title) || 'Health Summary';
  const when = s.generated_at ? formatDate(s.generated_at) : '—';
  const symptoms = (s.symptoms || '').toString().trim();
  const recommendations = (s.recommendations || '').toString().trim();
  const alert = (s.alert_message || '').toString().trim();
  const section = (heading, body) => body
    ? `<div style="margin-top:12px">
         <div style="font-size:11px;font-weight:700;letter-spacing:.05em;text-transform:uppercase;color:var(--text-secondary);margin-bottom:4px">${heading}</div>
         <div style="font-size:14px;color:var(--text);line-height:1.5;white-space:pre-wrap">${htmlEscape(body)}</div>
       </div>`
    : '';
  const alertBox = alert
    ? `<div style="margin-top:12px;display:flex;gap:10px;align-items:flex-start;background:#fef3c7;border:1px solid #f59e0b;border-radius:10px;padding:12px 14px">
         <div class="icon-box" style="background:transparent;flex:0 0 auto;padding:0">
           <svg width="18" height="18" fill="none" stroke="#92400e" stroke-width="2" viewBox="0 0 24 24" aria-hidden="true"><path d="M10.29 3.86 1.82 18a2 2 0 0 0 1.71 3h16.94a2 2 0 0 0 1.71-3L13.71 3.86a2 2 0 0 0-3.42 0z"/><line x1="12" y1="9" x2="12" y2="13"/><line x1="12" y1="17" x2="12.01" y2="17"/></svg>
         </div>
         <div style="font-size:14px;color:#92400e;line-height:1.5;white-space:pre-wrap;font-weight:500">${htmlEscape(alert)}</div>
       </div>`
    : '';
  const linkedBadge = s.linked_to_appointment
    ? `<span style="font-size:11px;font-weight:700;color:#059669;background:#d1fae5;border-radius:6px;padding:2px 8px;margin-top:4px;display:inline-block">linked to this appointment</span>`
    : '';
  return `<div style="border:1px solid var(--border);border-radius:12px;padding:16px;margin-bottom:14px;background:var(--surface)">
    <div style="display:flex;justify-content:space-between;align-items:baseline;gap:12px">
      <strong style="font-size:15px;color:var(--text)">${title}</strong>
      <span style="font-size:12px;color:var(--text-secondary);font-variant-numeric:tabular-nums;flex:0 0 auto">${when}</span>
    </div>
    ${linkedBadge}
    ${section('Symptoms', symptoms)}
    ${section('Recommendations', recommendations)}
    ${alertBox}
  </div>`;
}

function _summaryEmpty(msg) {
  return `<p style="color:var(--text-secondary);text-align:center;padding:32px 16px">${htmlEscape(msg)}</p>`;
}

async function openSummariesModal(patientId, patientName, appointmentId) {
  if (!patientId) return;
  const modal = document.getElementById('summaries-modal');
  const body = document.getElementById('summaries-body');
  document.getElementById('summaries-patient-label').textContent = patientName ? `Patient: ${patientName}` : '';
  body.innerHTML = `<p style="color:var(--text-secondary);text-align:center;padding:32px 16px"><span class="sk sk-text" style="width:200px;display:inline-block"></span></p>`;
  modal.classList.add('show');
  try {
    const url = appointmentId
      ? `/chat/summaries/patient/${patientId}?appointmentId=${appointmentId}`
      : `/chat/summaries/patient/${patientId}`;
    const data = await api.request('GET', url);
    const list = Array.isArray(data) ? data : [];
    body.innerHTML = list.length === 0
      ? _summaryEmpty(appointmentId ? 'No chat summary linked to this appointment.' : 'No chat summaries for this patient.')
      : list.map(_summaryCard).join('');
  } catch (e) {
    const m = (e && e.message ? e.message : '').toLowerCase();
    const noAccess = m.includes('access') || m.includes('relationship') || m.includes('forbidden') || m.includes('not allowed');
    body.innerHTML = _summaryEmpty(noAccess ? "No access to this patient's summaries." : (e.message || 'Failed to load summaries.'));
  }
}

function hideSummariesModal() {
  document.getElementById('summaries-modal').classList.remove('show');
}

// ── Availability ────────────────────────────────────────────────────────────
const DAY_NAMES = ['Sunday','Monday','Tuesday','Wednesday','Thursday','Friday','Saturday'];
let _availMap = {}; // dayOfWeek → row from API

async function loadAvailability() {
  const tbody = document.getElementById('avail-tbody');
  if (!tbody) return;
  tbody.innerHTML = DAY_NAMES.map((_, i) => `<tr><td colspan="5" style="padding:12px 16px"><span class="sk sk-text" style="width:${80+i*10}px"></span></td></tr>`).join('');
  try {
    const data = await api.get('/doctors/availability');
    const list = data || [];
    _availMap = {};
    list.forEach(r => { _availMap[r.day_of_week] = r; });
    renderAvailability();
  } catch (e) {
    showToast(e.message || 'Failed to load availability', 'error');
  }
}

function renderAvailability() {
  const tbody = document.getElementById('avail-tbody');
  if (!tbody) return;
  tbody.innerHTML = DAY_NAMES.map((name, dow) => {
    const row = _availMap[dow];
    const rowId = row ? row.id : '';
    const isActive = row ? row.is_active : false;
    const start = row ? (row.start_time || '').slice(0,5) : '';
    const end = row ? (row.end_time || '').slice(0,5) : '';
    const dur = row ? (row.slot_duration_minutes || 30) : 30;
    return `<tr style="border-bottom:1px solid var(--border)" id="avail-row-${dow}">
      <td style="padding:12px 16px;font-weight:500">${name}</td>
      <td style="padding:12px 8px;text-align:center">
        <input type="checkbox" id="avail-active-${dow}" ${isActive ? 'checked' : ''} style="accent-color:var(--primary);width:16px;height:16px;cursor:pointer">
      </td>
      <td style="padding:12px 8px"><input type="time" id="avail-start-${dow}" class="input" value="${htmlEscape(start)}" style="padding:6px 8px;font-size:13px;font-variant-numeric:tabular-nums;min-width:110px"></td>
      <td style="padding:12px 8px"><input type="time" id="avail-end-${dow}" class="input" value="${htmlEscape(end)}" style="padding:6px 8px;font-size:13px;font-variant-numeric:tabular-nums;min-width:110px"></td>
      <td style="padding:12px 8px">
        <select id="avail-dur-${dow}" aria-label="Availability slot duration for ${dow}" class="input" style="padding:6px 8px;font-size:13px;font-variant-numeric:tabular-nums">
          ${[15,20,30,45,60].map(m => `<option value="${m}" ${dur===m?'selected':''}>${m} min/slot</option>`).join('')}
        </select>
      </td>
    </tr>`;
  }).join('');
}

async function saveAllAvailability() {
  const btn = document.getElementById('avail-save-btn');
  if (btn) { btn.disabled = true; btn.textContent = 'Saving…'; }
  let saved = 0, errors = 0;
  for (let dow = 0; dow < 7; dow++) {
    const startTime = document.getElementById(`avail-start-${dow}`)?.value || '';
    const endTime = document.getElementById(`avail-end-${dow}`)?.value || '';
    const slotDurationMinutes = parseInt(document.getElementById(`avail-dur-${dow}`)?.value) || 30;
    const isActive = document.getElementById(`avail-active-${dow}`)?.checked ?? false;
    if (!startTime || !endTime) continue;
    if (startTime >= endTime) { showToast(`${DAY_NAMES[dow]}: end time must be after start`, 'error'); errors++; continue; }
    try {
      const existing = _availMap[dow];
      let result;
      if (existing) {
        result = await api.put(`/doctors/availability/${existing.id}`, { startTime, endTime, slotDurationMinutes, isActive });
      } else {
        result = await api.post('/doctors/availability', { dayOfWeek: dow, startTime, endTime, slotDurationMinutes });
      }
      _availMap[dow] = result;
      saved++;
    } catch (e) {
      showToast(`${DAY_NAMES[dow]}: ${e.message || 'save failed'}`, 'error');
      errors++;
    }
  }
  if (btn) { btn.disabled = false; btn.textContent = 'Save Schedule'; }
  if (saved > 0) { showToast(`Schedule saved (${saved} day${saved > 1 ? 's' : ''})`); await loadAvailability(); }
  else if (errors === 0) { showToast('Set start and end time for at least one day', 'error'); }
}

async function removeAvailDay(dow, availId) {
  try {
    await api.del(`/doctors/availability/${availId}`);
    delete _availMap[dow];
    renderAvailability();
    showToast('Availability removed');
  } catch (e) {
    showToast(e.message || 'Failed to remove availability', 'error');
  }
}

let _ppHist = [];
let _ppPatientId = null;
let _ppPatientName = '';

async function openPatientProfileModal(appointmentId, patientName, patientId) {
  document.getElementById('pp-modal-title').textContent = patientName ? `${patientName} — Profile` : 'Patient Profile';
  document.getElementById('pp-modal-body').innerHTML = '<p style="color:var(--text-secondary);text-align:center;padding:24px">Loading…</p>';
  document.getElementById('patient-profile-modal').classList.add('show');
  _ppPatientId = patientId || null;
  _ppPatientName = patientName || '';
  try {
    const data = await api.get(`/appointments/${appointmentId}/patient-profile`);
    const p = data.profile;
    const hist = data.medicalHistory || [];
    _ppHist = hist;
    const meds = data.medications || [];
    const rxList = data.prescriptions || [];
    const pastApts = data.pastAppointments || [];

    // Lab Results — all released results for this patient (any referring doctor),
    // returned by the access-gated patient-profile endpoint.
    const labResults = data.labResults || [];
    const labError = false;

    const sectionHeader = (title, icon, count) =>
      `<div style="display:flex;align-items:center;gap:8px;margin:22px 0 10px">
         <span style="font-size:14px">${icon || ''}</span>
         <span style="font-weight:700;font-size:12px;letter-spacing:.06em;color:var(--text-secondary);text-transform:uppercase">${title}</span>
         ${count ? `<span style="font-size:11px;font-weight:700;color:var(--text-secondary);background:var(--surface-raised,rgba(148,163,184,.12));border:1px solid var(--border);border-radius:999px;padding:1px 8px;font-variant-numeric:tabular-nums">${count}</span>` : ''}
       </div>`;

    const emptyState = (text) =>
      `<div style="font-size:12px;color:var(--text-secondary);text-align:center;padding:14px;border:1px dashed var(--border);border-radius:10px">${text}</div>`;

    const listCard = (items) =>
      `<div style="border:1px solid var(--border);border-radius:12px;overflow:hidden">` +
      items.map((inner, i) => `${i ? '<div style="height:1px;background:var(--border)"></div>' : ''}<div style="padding:10px 12px">${inner}</div>`).join('') +
      `</div>`;

    const row = (label, value) => value
      ? `<div style="display:flex;justify-content:space-between;align-items:flex-start;padding:8px 0;border-bottom:1px solid var(--border)"><span style="color:var(--text-secondary);font-size:13px;flex-shrink:0;margin-right:12px">${label}</span><span style="font-size:13px;font-weight:600;text-align:right">${htmlEscape(String(value))}</span></div>`
      : '';

    const dob = p.date_of_birth ? formatDate(p.date_of_birth) : null;
    const age = (() => {
      if (!p.date_of_birth) return null;
      const [y, mo, d] = p.date_of_birth.split('T')[0].split('-').map(Number);
      const now = new Date();
      let a = now.getFullYear() - y;
      if (now.getMonth() + 1 < mo || (now.getMonth() + 1 === mo && now.getDate() < d)) a--;
      return a >= 0 && a < 150 ? a : null;
    })();

    const chip = (label, value) => value
      ? `<div style="background:var(--surface-raised,rgba(148,163,184,.10));border:1px solid var(--border);border-radius:10px;padding:8px 14px">
           <div style="font-size:10px;letter-spacing:.06em;text-transform:uppercase;color:var(--text-secondary)">${label}</div>
           <div style="font-size:14px;font-weight:700;margin-top:2px;font-variant-numeric:tabular-nums">${htmlEscape(String(value))}</div>
         </div>`
      : '';

    const chipsHtml = [
      chip('Age', age != null ? `${age} yrs` : null),
      chip('Date of Birth', dob),
      chip('Gender', p.gender),
      chip('Blood Type', p.blood_type),
    ].filter(Boolean).join('');
    const chipsBlock = chipsHtml
      ? `<div style="display:flex;flex-wrap:wrap;gap:8px">${chipsHtml}</div>`
      : '';

    const allergiesBlock = p.allergies
      ? `<div style="display:flex;gap:10px;align-items:flex-start;background:rgba(239,68,68,.08);border:1px solid rgba(239,68,68,.35);border-radius:10px;padding:10px 12px;margin-top:10px">
           <span style="font-size:15px;line-height:1.1">⚠️</span>
           <div><div style="font-size:10px;letter-spacing:.06em;text-transform:uppercase;color:var(--danger);font-weight:700">Allergies</div>
             <div style="font-size:13px;font-weight:600;margin-top:2px">${htmlEscape(String(p.allergies))}</div></div>
         </div>`
      : '';

    const detailRows = [
      row('Chronic Diseases', p.chronic_diseases),
      row('Previous Operations', p.previous_operations),
      row('Transplants', p.transplants),
      row('Organ Donor', p.organ_donor != null ? (p.organ_donor ? 'Yes' : 'No') : null),
      row('Emergency Contact', p.emergency_contact_name
        ? p.emergency_contact_name + (p.emergency_contact_phone ? ' · ' + p.emergency_contact_phone : '')
        : null),
    ].join('');

    const profileHtml = (chipsHtml || allergiesBlock || detailRows)
      ? `${chipsBlock}${allergiesBlock}${detailRows ? `<div style="margin-top:10px">${detailRows}</div>` : ''}`
      : `<p style="color:var(--text-secondary);font-size:13px;text-align:center;padding:8px 0">No profile information on record</p>`;

    const medsHtml = meds.length === 0
      ? emptyState('No active medications')
      : listCard(meds.map(m => `<div style="font-size:13px;font-weight:600">${htmlEscape(m.name || '')}</div>
          <div style="font-size:12px;color:var(--text-secondary);margin-top:2px">${[m.dosage, m.frequency].filter(Boolean).map(htmlEscape).join(' · ')}${m.prescribing_doctor ? ` — ${htmlEscape(m.prescribing_doctor)}` : ''}</div>`));

    const rxHtml = rxList.length === 0
      ? emptyState('No prescriptions on record')
      : listCard(rxList.map(rx => {
          const itemsHtml = (rx.items || []).length === 0 ? '' :
            `<div style="margin-top:6px;padding-left:10px;border-left:2px solid var(--border);display:flex;flex-direction:column;gap:2px">` +
            rx.items.map(i => `<div style="font-size:12px;color:var(--text-secondary)">${htmlEscape(i.name || '')}${i.dosage ? ' ' + htmlEscape(i.dosage) : ''}${i.frequency ? ' · ' + htmlEscape(i.frequency) : ''}${i.duration ? ' · ' + htmlEscape(i.duration) : ''}</div>`).join('') + `</div>`;
          return `<div style="display:flex;justify-content:space-between;align-items:baseline;gap:8px">
              <span style="font-size:13px;font-weight:600">${htmlEscape(rx.doctor_name || 'Unknown Doctor')}</span>
              <span style="font-size:11px;color:var(--text-secondary);flex-shrink:0">${htmlEscape(rx.prescribed_at || '')}</span>
            </div>
            ${rx.diagnosis ? `<div style="font-size:13px;margin-top:3px">${htmlEscape(rx.diagnosis)}</div>` : ''}
            ${rx.notes ? `<div style="font-size:12px;color:var(--text-secondary);margin-top:2px">${htmlEscape(rx.notes)}</div>` : ''}
            ${itemsHtml}`;
        }));

    const labHtml = labError
      ? emptyState('Could not load lab results — try again')
      : labResults.length === 0
        ? emptyState('No released lab results')
        : listCard(labResults.map(r => {
            const items = Array.isArray(r.items) ? r.items.filter(i => i && i.testName) : [];
            const abnormal = items.filter(i => (i.flag || 'normal').toLowerCase() !== 'normal');
            const itemsHtml = items.length === 0 ? '' :
              `<div style="margin-top:6px;padding-left:10px;border-left:2px solid var(--border);display:flex;flex-direction:column;gap:2px">` +
              items.map(i => {
                const isAbn = (i.flag || 'normal').toLowerCase() !== 'normal';
                const val = [htmlEscape(i.value) || '—', htmlEscape(i.unit) || ''].join(' ').trim();
                return `<div style="font-size:12px;color:var(--text-secondary);display:flex;justify-content:space-between;gap:8px">
                    <span>${htmlEscape(i.testName)}</span>
                    <span style="flex-shrink:0;${isAbn ? 'color:var(--danger);font-weight:700' : ''}">${val}${isAbn ? ` (${htmlEscape(String(i.flag)).toUpperCase()})` : ''}</span>
                  </div>`;
              }).join('') + `</div>`;
            const pdf = r.documentUrl
              ? `<a href="${htmlEscape(r.documentUrl)}" target="_blank" rel="noopener" style="font-size:12px;color:var(--primary);font-weight:600">View PDF ↗</a>`
              : '';
            return `<div style="display:flex;justify-content:space-between;align-items:baseline;gap:8px">
                <span style="font-size:13px;font-weight:600">${htmlEscape(r.lab_name) || 'Lab'}${r.order_number ? ` · #${htmlEscape(r.order_number)}` : ''}</span>
                <span style="font-size:11px;color:var(--text-secondary);flex-shrink:0">${htmlEscape(r.result_date) || ''}</span>
              </div>
              ${abnormal.length ? `<div style="font-size:11px;color:var(--danger);font-weight:700;margin-top:2px">${abnormal.length} abnormal</div>` : ''}
              ${itemsHtml}
              ${pdf ? `<div style="margin-top:6px">${pdf}</div>` : ''}`;
          }));

    const pastAptsHtml = pastApts.length === 0
      ? emptyState('No completed appointments')
      : listCard(pastApts.map(a => `<div style="display:flex;justify-content:space-between;align-items:baseline;gap:8px">
          <div>
            <div style="font-size:13px;font-weight:600">${htmlEscape(a.doctor_name || '')}</div>
            ${a.appointment_type ? `<div style="font-size:12px;color:var(--text-secondary)">${htmlEscape(a.appointment_type)}</div>` : ''}
          </div>
          <span style="font-size:11px;color:var(--text-secondary);flex-shrink:0">${htmlEscape(a.date || '')}</span>
        </div>`));

    const histHtml = hist.length === 0
      ? emptyState('No history on record')
      : `<div style="border:1px solid var(--border);border-radius:12px;overflow:hidden">` +
        hist.map((h, i) => `${i ? '<div style="height:1px;background:var(--border)"></div>' : ''}<div class="pp-hist-item" data-hist-idx="${i}" role="button" tabindex="0" style="padding:10px 12px">
          <div style="display:flex;justify-content:space-between;gap:8px;align-items:center">
            <span style="font-size:12px;color:var(--text-secondary)">${htmlEscape(h.event_type || '')}</span>
            <span style="font-size:11px;color:var(--text-secondary);flex-shrink:0;display:flex;align-items:center;gap:6px">${htmlEscape(h.event_date || '')}<span style="opacity:.45;font-size:15px">›</span></span>
          </div>
          ${h.doctor_name ? `<div style="font-size:13px;font-weight:600;margin-top:2px">${htmlEscape(h.doctor_name)}</div>` : ''}
          ${h.diagnosis ? `<div style="font-size:13px">${htmlEscape(h.diagnosis)}</div>` : ''}
          ${h.notes ? `<div style="font-size:12px;color:var(--text-secondary);white-space:nowrap;overflow:hidden;text-overflow:ellipsis">${htmlEscape(h.notes)}</div>` : ''}
        </div>`).join('') +
        `</div>`;

    const chatBtn = _ppPatientId
      ? `<button class="btn btn-sm btn-outline" data-action="view-chat-summaries" type="button" style="width:100%;margin-bottom:4px">💬 View AI Chat Summaries</button>`
      : '';

    document.getElementById('pp-modal-body').innerHTML =
      chatBtn +
      sectionHeader('Patient Info', '🧑') + profileHtml +
      sectionHeader('Current Medications', '💊', meds.length) + medsHtml +
      sectionHeader('Prescription History', '📋', rxList.length) + rxHtml +
      sectionHeader('Lab Results', '🧪', labResults.length) + labHtml +
      sectionHeader('Past Appointments', '📅', pastApts.length) + pastAptsHtml +
      sectionHeader('Medical History', '🩺', hist.length) + histHtml;
  } catch (e) {
    document.getElementById('pp-modal-body').innerHTML = `<p style="color:var(--danger);text-align:center;padding:24px">${htmlEscape(e.message) || 'Failed to load profile'}</p>`;
  }
}

function closePatientProfileModal() {
  document.getElementById('patient-profile-modal').classList.remove('show');
}

function openHistoryDetail(idx) {
  const h = _ppHist[idx];
  if (!h) return;
  const titleRaw = h.event_type || 'Record Detail';
  document.getElementById('hd-modal-title').textContent =
    titleRaw.charAt(0).toUpperCase() + titleRaw.slice(1);
  const block = (label, value, pre) => value
    ? `<div style="margin-top:14px"><div style="font-size:10px;letter-spacing:.06em;text-transform:uppercase;color:var(--text-secondary);font-weight:700;margin-bottom:4px">${label}</div><div style="font-size:14px;${pre ? 'white-space:pre-wrap;line-height:1.5' : 'font-weight:600'}">${htmlEscape(String(value))}</div></div>`
    : '';
  const body = block('Date', h.event_date) + block('Provider', h.doctor_name) +
    block('Diagnosis', h.diagnosis) + block('Notes', h.notes, true);
  document.getElementById('hd-modal-body').innerHTML = body ||
    `<p style="color:var(--text-secondary);text-align:center;padding:16px">No additional detail on record.</p>`;
  document.getElementById('history-detail-modal').classList.add('show');
}

function closeHistoryDetail() {
  document.getElementById('history-detail-modal').classList.remove('show');
}

// Delegated clicks inside the patient-profile modal body (re-rendered each open)
document.getElementById('pp-modal-body')?.addEventListener('click', (e) => {
  const histEl = e.target.closest('[data-hist-idx]');
  if (histEl) { openHistoryDetail(Number(histEl.dataset.histIdx)); return; }
  const csBtn = e.target.closest('[data-action="view-chat-summaries"]');
  if (csBtn) { openSummariesModal(_ppPatientId, _ppPatientName); return; }
});

// ── Released Lab Results (doctor view) ────────────────────────────────────────
let _labResultsCache = [];
async function loadLabResults() {
  try {
    const data = await api.get('/lab/doctor-results');
    _labResultsCache = Array.isArray(data) ? data : [];
    const tbody = document.getElementById('results-tbody');
    if (_labResultsCache.length === 0) {
      tbody.innerHTML = '<tr><td colspan="7" style="text-align:center;padding:24px;color:var(--text-secondary)">No results released yet.</td></tr>';
      return;
    }
    tbody.innerHTML = _labResultsCache.map(r => {
      const items = Array.isArray(r.items) ? r.items.filter(i => i && i.testName) : [];
      const doc = r.documentUrl
        ? `<a href="${htmlEscape(r.documentUrl)}" target="_blank" rel="noopener" class="btn btn-sm">View PDF</a>`
        : '—';
      const name = `${htmlEscape(r.first_name) || ''} ${htmlEscape(r.last_name) || ''}`.trim() || '—';
      return `<tr>
        <td><strong>${htmlEscape(r.order_number)}</strong></td>
        <td>${name}</td>
        <td>${htmlEscape(r.lab_name) || '—'}</td>
        <td>${htmlEscape(r.result_date) || '—'}</td>
        <td style="font-size:12px">${items.length} test(s)</td>
        <td>${doc}</td>
        <td><button class="btn btn-sm btn-primary" onclick="openResultsDetailModal('${htmlEscape(String(r.id))}')">Details</button></td>
      </tr>`;
    }).join('');
  } catch (e) { console.error('loadLabResults', e); }
}

function openResultsDetailModal(resultId) {
  const r = _labResultsCache.find(x => String(x.id) === String(resultId));
  if (!r) return;
  const items = Array.isArray(r.items) ? r.items.filter(i => i && i.testName) : [];
  const patient = `${htmlEscape(r.first_name) || ''} ${htmlEscape(r.last_name) || ''}`.trim();
  const itemsHtml = items.length === 0
    ? '<p style="color:var(--text-secondary)">No structured items — see attached document.</p>'
    : items.map(i => {
        const flag = (i.flag || 'normal').toLowerCase();
        const abnormal = flag && flag !== 'normal';
        const val = [htmlEscape(i.value) || '—', htmlEscape(i.unit) || ''].join(' ').trim();
        return `<div style="border-bottom:1px solid var(--border);padding:10px 0;font-size:13px">
          <div style="display:flex;justify-content:space-between;align-items:center">
            <strong>${htmlEscape(i.testName)}</strong>
            ${abnormal ? `<span class="badge badge-warning">${htmlEscape(flag).toUpperCase()}</span>` : ''}
          </div>
          <div style="display:grid;grid-template-columns:1fr 1fr;gap:12px;margin-top:6px;color:var(--text-secondary)">
            <div>Value: <strong>${val}</strong></div>
            <div>Ref: ${htmlEscape(i.referenceRange) || '—'}</div>
          </div>
        </div>`;
      }).join('');
  const modal = document.createElement('div');
  modal.className = 'modal-overlay show';
  modal.innerHTML = `<div class="modal" style="max-width:520px;width:100%">
    <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:12px">
      <h3 style="margin:0">Results: ${htmlEscape(r.order_number)}</h3>
      <button class="btn btn-sm" onclick="this.closest('.modal-overlay').remove()">✕</button>
    </div>
    <p style="color:var(--text-secondary);margin:0 0 12px">Patient: <strong>${patient || '—'}</strong></p>
    <div style="max-height:60vh;overflow-y:auto">${itemsHtml}</div>
    ${r.documentUrl ? `<a href="${htmlEscape(r.documentUrl)}" target="_blank" rel="noopener" class="btn btn-primary" style="margin-top:14px;display:inline-block">Open Document</a>` : ''}
  </div>`;
  modal.addEventListener('click', (ev) => { if (ev.target === modal) modal.remove(); });
  document.body.appendChild(modal);
}
window.openResultsDetailModal = openResultsDetailModal;

window.openHistoryDetail = openHistoryDetail;
window.closeHistoryDetail = closeHistoryDetail;

// Click the dimmed backdrop (outside the .modal card) to dismiss any open overlay.
// target === overlay only when the padding/backdrop is clicked, not inner content.
document.addEventListener('click', (e) => {
  const ov = e.target;
  if (ov instanceof Element && ov.classList.contains('modal-overlay') && ov.classList.contains('show')) {
    ov.classList.remove('show');
  }
});

loadProfile();
loadAppointments();

// Live updates via Socket.IO — no page refresh needed
(function initLiveUpdates() {
  if (typeof io === 'undefined') return;
  const token = localStorage.getItem('access_token');
  if (!token) return;
  const socket = io({ auth: { token }, reconnectionAttempts: 5 });
  socket.on('new_appointment', () => loadAppointments());
  socket.on('appointment_status_changed', () => loadAppointments());
  socket.on('connect_error', () => {});
})();

// Expose functions needed by inline HTML handlers
window.showPrescriptionModal = showPrescriptionModal;
window.hideModal = hideModal;
window.submitPrescription = submitPrescription;
window.hideCompleteVisitModal = hideCompleteVisitModal;
window.cvCheckChange = cvCheckChange;
window.cvAddReferralRow = cvAddReferralRow;
window.cvRemoveReferralRow = cvRemoveReferralRow;
window.submitCompleteVisit = submitCompleteVisit;
window.saveProfile = saveProfile;
window.updateApptStatus = updateApptStatus;
window.loadAppointments = loadAppointments;
window.refreshAppointments = refreshAppointments;
window.toggleApptToday = toggleApptToday;
window.openCompleteVisitModal = openCompleteVisitModal;
window.cancelAppt = cancelAppt;
window.saveAllAvailability = saveAllAvailability;
window.removeAvailDay = removeAvailDay;
window.openSummariesModal = openSummariesModal;
window.hideSummariesModal = hideSummariesModal;

function openEditStaff(staffId) {
  const s = _staffCache.get(staffId);
  if (!s) return;
  const permissions = Array.isArray(s.permissions) ? s.permissions : JSON.parse(s.permissions || '[]');
  document.getElementById('edit-staff-id').value = staffId;
  document.getElementById('edit-staff-name').value = s.staff_name;
  document.getElementById('edit-staff-role').value = s.role_name;
  document.getElementById('edit-staff-notes').value = s.notes || '';
  document.getElementById('edit-staff-active').checked = s.is_active !== false;
  document.querySelectorAll('#edit-staff-permissions input[type=checkbox]').forEach(c => {
    c.checked = permissions.includes(c.value);
  });
  document.getElementById('edit-staff-modal').style.display = 'flex';
}

async function submitEditStaff() {
  const staffId = document.getElementById('edit-staff-id').value;
  const staffName = document.getElementById('edit-staff-name').value.trim();
  const roleName = document.getElementById('edit-staff-role').value.trim();
  const notes = document.getElementById('edit-staff-notes').value.trim();
  const isActive = document.getElementById('edit-staff-active').checked;
  const permissions = [...document.querySelectorAll('#edit-staff-permissions input[type=checkbox]:checked')].map(c => c.value);
  if (!staffName || !roleName) { showToast('Name and role are required', 'error'); return; }
  try {
    await api.put(`/staff/team/${staffId}`, { staffName, roleName, permissions, notes: notes || null, isActive });
    document.getElementById('edit-staff-modal').style.display = 'none';
    showToast('Staff member updated');
    loadStaff();
  } catch (e) { showToast(e.message || 'Failed to update staff', 'error'); }
}

window.openPatientProfileModal = openPatientProfileModal;
window.closePatientProfileModal = closePatientProfileModal;
window.openAddStaffModal = openAddStaffModal;
window.submitAddStaff = submitAddStaff;
window.removeStaff = removeStaff;
window.openEditStaff = openEditStaff;
window.submitEditStaff = submitEditStaff;
