if (!api.isLoggedIn()) { window.location.href = '/login'; }
else { const _u = api.getUser(); if (!_u || _u.role !== 'hospital') api.logout(); }

const _staffCache = new Map();

document.querySelectorAll('.sidebar nav a[data-tab]').forEach(a => {
  a.addEventListener('click', (e) => {
    e.preventDefault();
    document.querySelectorAll('.sidebar nav a').forEach(l => l.classList.remove('active'));
    a.classList.add('active');
    document.querySelectorAll('main > section').forEach(s => s.style.display = 'none');
    document.getElementById(`tab-${a.dataset.tab}`).style.display = 'block';
    if (a.dataset.tab === 'appointments') loadHospitalAppointments();
    if (a.dataset.tab === 'patients') loadHospitalPatients();
    if (a.dataset.tab === 'departments') loadHospitalInfo();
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


async function loadHospitalInfo() {
  try {
    const data = await api.get('/hospital/info');
    const navCrm = document.getElementById('nav-crm');
    if (navCrm) navCrm.style.display = data.subscription_tier === 'premium' ? '' : 'none';
    const depts = data.departments || [];
    document.getElementById('stat-depts').textContent = depts.length;
    document.getElementById('dept-list').innerHTML = depts.length
      ? depts.map(d => `<p style="padding:8px 0;border-bottom:1px solid var(--border)">🏢 ${htmlEscape(d.name)}</p>`).join('')
      : '<p style="color:var(--text-secondary)">No departments added.</p>';
    if (document.getElementById('prof-name')) {
      document.getElementById('prof-name').value = data.name || '';
      document.getElementById('prof-phone').value = data.phone || '';
      document.getElementById('prof-email').value = api.getUser()?.email || '';
      document.getElementById('prof-address').value = data.address || '';
      initGeoSelects('prof-country', 'prof-city', data.country || '', data.city || '');
    }
  } catch (e) { console.error(e); }
}

async function saveHospitalProfile() {
  const btn = document.getElementById('prof-save-btn');
  btn.disabled = true;
  try {
    await api.put('/hospital/info', {
      name: document.getElementById('prof-name').value.trim(),
      phone: document.getElementById('prof-phone').value.trim(),
      address: document.getElementById('prof-address').value.trim(),
      city: document.getElementById('prof-city').value.trim(),
      country: document.getElementById('prof-country').value.trim(),
    });
    showToast('Hospital profile saved');
  } catch (e) { showToast(e.message || 'Failed to save', 'error'); }
  finally { btn.disabled = false; }
}

async function loadHospitalAppointments() {
  document.getElementById('appts-tbody').innerHTML = Array.from({ length: 5 }, () =>
    `<tr class="sk-row"><td><span class="sk sk-text" style="width:100px"></span></td><td><span class="sk sk-text" style="width:90px"></span></td><td><span class="sk sk-text" style="width:80px"></span></td><td><span class="sk sk-text" style="width:70px"></span></td><td><span class="sk sk-text" style="width:60px"></span></td></tr>`
  ).join('');
  try {
    const data = await api.get('/hospital/appointments');
    document.getElementById('stat-appts').textContent = data.length;
    document.getElementById('appts-tbody').innerHTML = data.map(a => `<tr>
      <td>${htmlEscape(a.patient_first) || ''} ${htmlEscape(a.patient_last) || ''}</td>
      <td>Dr. ${htmlEscape(a.doctor_first) || ''} ${htmlEscape(a.doctor_last) || ''}</td>
      <td>${htmlEscape(a.specialization) || ''}</td>
      <td>${formatDate(a.appointment_date)}</td>
      <td><span class="badge badge-${a.status === 'confirmed' ? 'success' : 'warning'}">${htmlEscape(a.status)}</span></td>
    </tr>`).join('');
  } catch (e) { console.error(e); }
}

async function loadHospitalPatients() {
  document.getElementById('patients-tbody').innerHTML = Array.from({ length: 4 }, () =>
    `<tr class="sk-row"><td><span class="sk sk-text" style="width:100px"></span></td><td><span class="sk sk-text" style="width:80px"></span></td><td><span class="sk sk-text" style="width:70px"></span></td><td><span class="sk sk-text" style="width:80px"></span></td><td><span class="sk sk-text" style="width:60px"></span></td></tr>`
  ).join('');
  try {
    const data = await api.get('/hospital/patients');
    document.getElementById('stat-patients').textContent = data.length;
    document.getElementById('patients-tbody').innerHTML = data.map(p => `<tr>
      <td>${htmlEscape(p.first_name) || ''} ${htmlEscape(p.last_name) || ''}</td>
      <td>${htmlEscape(p.phone) || '—'}</td>
      <td>${formatDate(p.appointment_date)}</td>
      <td>${htmlEscape(p.appointment_type) || 'Consultation'}</td>
      <td><span class="badge badge-info">${htmlEscape(p.status)}</span></td>
    </tr>`).join('');
  } catch (e) { console.error(e); }
}

async function addDepartment() {
  const name = prompt('Department name:');
  if (name) {
    try {
      await api.post('/hospital/departments', { name });
      loadHospitalInfo();
      showToast('Department added');
    } catch (e) { showToast(e.message || 'Failed to add department', 'error'); }
  }
}

loadHospitalInfo();
loadHospitalAppointments();
loadHospitalPatients();

(function initLiveUpdates() {
  if (typeof io === 'undefined') return;
  const token = localStorage.getItem('access_token');
  if (!token) return;
  const socket = io({ auth: { token }, reconnectionAttempts: 5 });
  socket.on('new_appointment', () => { loadHospitalAppointments(); loadHospitalPatients(); });
  socket.on('connect_error', () => {});
})();

// Expose functions needed by inline HTML handlers
window.saveHospitalProfile = saveHospitalProfile;
window.addDepartment = addDepartment;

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

window.openAddStaffModal = openAddStaffModal;
window.submitAddStaff = submitAddStaff;
window.removeStaff = removeStaff;
window.openEditStaff = openEditStaff;
window.submitEditStaff = submitEditStaff;
