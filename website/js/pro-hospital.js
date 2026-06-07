// pro-hospital.js — Pro feature tabs for the Hospital dashboard

async function checkProAccess() {
  try {
    const data = await api.get('/users/profile');
    const isPro = data.subscription_tier === 'premium';
    const banner = document.getElementById('upgradeBanner');
    if (banner) banner.style.display = isPro ? 'none' : 'flex';
    document.querySelectorAll('[data-pro="true"]').forEach(el => {
      el.style.opacity = isPro ? '1' : '0.5';
      el.style.pointerEvents = isPro ? 'auto' : 'none';
    });
  } catch(e) { /* silent */ }
}

// ── Bed Management ────────────────────────────────────────────────────────────

function bedStatusBadge(status) {
  const map = { available: ['#d1fae5','#065f46'], occupied: ['#fef3c7','#92400e'], maintenance: ['#fee2e2','#991b1b'] };
  const [bg, color] = map[status] || ['#f3f4f6','#374151'];
  return `<span style="background:${bg};color:${color};font-size:11px;padding:2px 8px;border-radius:4px;font-weight:600">${status}</span>`;
}

async function loadBeds() {
  const el = document.getElementById('beds-grid');
  if (!el) return;
  el.innerHTML = '<p style="color:var(--text-tertiary);padding:20px">Loading…</p>';
  try {
    const data = await api.get('/pro-hospital/beds', { bust: true });
    const list = data.beds || data || [];
    if (!list.length) { el.innerHTML = '<p style="color:var(--text-tertiary);padding:20px">No beds configured.</p>'; return; }
    // Group by ward
    const wards = {};
    list.forEach(b => { const w = b.ward || 'General'; (wards[w] = wards[w]||[]).push(b); });
    el.innerHTML = Object.entries(wards).map(([ward, beds]) => `
      <div style="margin-bottom:24px">
        <h4 style="margin:0 0 12px;color:var(--text-secondary);font-size:13px;text-transform:uppercase;letter-spacing:.05em">${ward}</h4>
        <div style="display:grid;grid-template-columns:repeat(auto-fill,minmax(180px,1fr));gap:12px">
          ${beds.map(b => `
            <div style="border:1px solid var(--border);border-radius:var(--radius);padding:14px;background:var(--surface)">
              <div style="font-weight:600;margin-bottom:6px">Bed ${b.bed_number || b.id}</div>
              <div style="margin-bottom:10px">${bedStatusBadge(b.status)}</div>
              ${b.status === 'available'
                ? `<button class="btn btn-sm btn-primary" style="width:100%" onclick="showAdmitModal('${b.id}')">Admit</button>`
                : b.status === 'occupied'
                ? `<button class="btn btn-sm btn-outline" style="width:100%" onclick="dischargeBed('${b.id}')">Discharge</button>`
                : ''}
            </div>`).join('')}
        </div>
      </div>`).join('');
  } catch(e) { el.innerHTML = `<p style="color:var(--error);padding:20px">${e.message}</p>`; }
}

function showAdmitModal(bedId) {
  document.getElementById('admit-bed-id').value = bedId;
  document.getElementById('admit-patient').value = '';
  document.getElementById('admit-diagnosis').value = '';
  document.getElementById('admit-discharge-date').value = '';
  document.getElementById('admit-modal').style.display = 'flex';
}
function hideAdmitModal() { document.getElementById('admit-modal').style.display = 'none'; }

async function submitAdmit() {
  const bed_id = document.getElementById('admit-bed-id').value;
  const patient_id = document.getElementById('admit-patient').value.trim();
  const diagnosis = document.getElementById('admit-diagnosis').value.trim();
  const expected_discharge = document.getElementById('admit-discharge-date').value;
  if (!patient_id || !diagnosis) { showToast('Patient and diagnosis required', 'error'); return; }
  try {
    await api.post('/pro-hospital/beds/admit', { bed_id, patient_id, diagnosis, expected_discharge });
    showToast('Patient admitted');
    hideAdmitModal();
    loadBeds();
  } catch(e) { showToast(e.message, 'error'); }
}

async function dischargeBed(bedId) {
  if (!confirm('Discharge patient from this bed?')) return;
  try { await api.post('/pro-hospital/beds/discharge', { bed_id: bedId }); showToast('Discharged'); loadBeds(); }
  catch(e) { showToast(e.message, 'error'); }
}

// ── Shifts ────────────────────────────────────────────────────────────────────

async function loadShifts() {
  const el = document.getElementById('shifts-container');
  if (!el) return;
  el.innerHTML = '<p style="color:var(--text-tertiary);padding:20px">Loading…</p>';
  try {
    const data = await api.get('/pro-hospital/shifts', { bust: true });
    const list = data.shifts || data || [];
    if (!list.length) { el.innerHTML = '<p style="color:var(--text-tertiary);padding:20px">No shifts scheduled.</p>'; return; }
    const days = ['Mon','Tue','Wed','Thu','Fri','Sat','Sun'];
    const staff = [...new Set(list.map(s => s.staff_id))];
    el.innerHTML = `<div style="overflow-x:auto"><table style="width:100%;border-collapse:collapse;font-size:13px">
      <thead><tr>
        <th style="padding:8px;text-align:left;border-bottom:2px solid var(--border)">Staff</th>
        ${days.map(d => `<th style="padding:8px;text-align:center;border-bottom:2px solid var(--border)">${d}</th>`).join('')}
      </tr></thead>
      <tbody>
        ${staff.map(sid => {
          const memberShifts = list.filter(s => s.staff_id === sid);
          return `<tr>
            <td style="padding:8px;font-weight:500;border-bottom:1px solid var(--border)">${sid}</td>
            ${days.map(day => {
              const s = memberShifts.find(sh => new Date(sh.shift_date).toLocaleDateString('en-US',{weekday:'short'}) === day);
              return `<td style="padding:6px 8px;text-align:center;border-bottom:1px solid var(--border)">
                ${s ? `<span style="background:#dbeafe;color:#1e40af;font-size:11px;padding:2px 6px;border-radius:4px">${s.start_time}–${s.end_time}</span>` : ''}
              </td>`;
            }).join('')}
          </tr>`;
        }).join('')}
      </tbody>
    </table></div>`;
  } catch(e) { el.innerHTML = `<p style="color:var(--error);padding:20px">${e.message}</p>`; }
}

function showShiftModal() {
  ['shift-staff','shift-dept','shift-date','shift-start','shift-end','shift-role'].forEach(id => { const el = document.getElementById(id); if(el) el.value=''; });
  document.getElementById('shift-modal').style.display = 'flex';
}
function hideShiftModal() { document.getElementById('shift-modal').style.display = 'none'; }

async function saveShift() {
  const payload = {
    staff_id: document.getElementById('shift-staff').value.trim(),
    department_id: document.getElementById('shift-dept').value.trim(),
    shift_date: document.getElementById('shift-date').value,
    start_time: document.getElementById('shift-start').value,
    end_time: document.getElementById('shift-end').value,
    role: document.getElementById('shift-role').value.trim(),
  };
  if (!payload.staff_id || !payload.shift_date) { showToast('Staff ID and date required', 'error'); return; }
  try {
    await api.post('/pro-hospital/shifts', payload);
    showToast('Shift scheduled');
    hideShiftModal();
    loadShifts();
  } catch(e) {
    if (e.message?.includes('409') || e.message?.toLowerCase().includes('conflict')) showToast('Shift conflict — staff already scheduled', 'error');
    else showToast(e.message, 'error');
  }
}

// ── Operating Rooms ───────────────────────────────────────────────────────────

async function loadORRooms() {
  const el = document.getElementById('or-list');
  if (!el) return;
  el.innerHTML = '<p style="color:var(--text-tertiary);padding:20px">Loading…</p>';
  try {
    const data = await api.get('/pro-hospital/or-rooms', { bust: true });
    const list = data.rooms || data || [];
    if (!list.length) { el.innerHTML = '<p style="color:var(--text-tertiary);padding:20px">No OR rooms configured.</p>'; return; }
    el.innerHTML = list.map(room => `
      <div style="border:1px solid var(--border);border-radius:var(--radius);padding:16px;margin-bottom:12px">
        <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:10px">
          <span style="font-weight:600">${room.name || `OR ${room.id}`}</span>
          <button class="btn btn-sm btn-primary" onclick="showORBookModal('${room.id}')">Book</button>
        </div>
        ${room.current_booking ? `<div style="font-size:13px;color:var(--text-secondary)">${room.current_booking.procedure} — ${formatDate(room.current_booking.scheduled_at)}</div>` : '<div style="font-size:13px;color:var(--success)">Available</div>'}
      </div>`).join('');
  } catch(e) { el.innerHTML = `<p style="color:var(--error);padding:20px">${e.message}</p>`; }
}

function showORBookModal(roomId) {
  document.getElementById('or-room-id').value = roomId;
  ['or-doctor','or-sched','or-duration','or-procedure'].forEach(id => { const el = document.getElementById(id); if(el) el.value=''; });
  document.getElementById('or-modal').style.display = 'flex';
}
function hideORModal() { document.getElementById('or-modal').style.display = 'none'; }

async function saveORBooking() {
  const payload = {
    room_id: document.getElementById('or-room-id').value,
    doctor_id: document.getElementById('or-doctor').value.trim(),
    scheduled_at: document.getElementById('or-sched').value,
    duration_minutes: parseInt(document.getElementById('or-duration').value) || 60,
    procedure_name: document.getElementById('or-procedure').value.trim(),
  };
  if (!payload.doctor_id || !payload.scheduled_at || !payload.procedure_name) { showToast('Doctor, time, and procedure required', 'error'); return; }
  try {
    await api.post('/pro-hospital/or-rooms/book', payload);
    showToast('OR booked');
    hideORModal();
    loadORRooms();
  } catch(e) { showToast(e.message, 'error'); }
}

// ── Equipment ─────────────────────────────────────────────────────────────────

async function loadEquipment() {
  const tbody = document.getElementById('equipment-tbody');
  if (!tbody) return;
  tbody.innerHTML = '<tr><td colspan="5" style="text-align:center;padding:20px;color:var(--text-tertiary)">Loading…</td></tr>';
  try {
    const data = await api.get('/pro-hospital/equipment', { bust: true });
    const list = data.equipment || data || [];
    const today = new Date();
    if (!list.length) { tbody.innerHTML = '<tr><td colspan="5" style="text-align:center;padding:20px;color:var(--text-tertiary)">No equipment.</td></tr>'; return; }
    tbody.innerHTML = list.map(eq => {
      const overdue = eq.next_maintenance_at && new Date(eq.next_maintenance_at) < today;
      return `<tr>
        <td style="font-weight:500">${eq.name}</td>
        <td>${eq.category || '—'}</td>
        <td>${formatDate(eq.last_maintenance_at)}</td>
        <td style="${overdue ? 'color:var(--error);font-weight:600' : ''}">${formatDate(eq.next_maintenance_at)}</td>
        <td><button class="btn btn-sm btn-outline" onclick="showMaintenanceModal('${eq.id}','${eq.name}')">Log Maintenance</button></td>
      </tr>`;
    }).join('');
  } catch(e) { tbody.innerHTML = `<tr><td colspan="5" style="text-align:center;padding:20px;color:var(--error)">${e.message}</td></tr>`; }
}

function showMaintenanceModal(equipId, equipName) {
  document.getElementById('maint-equip-id').value = equipId;
  document.getElementById('maint-equip-name').textContent = equipName;
  document.getElementById('maint-result').value = '';
  document.getElementById('maint-pass').checked = true;
  document.getElementById('maint-notes').value = '';
  document.getElementById('maint-modal').style.display = 'flex';
}
function hideMaintenanceModal() { document.getElementById('maint-modal').style.display = 'none'; }

async function saveMaintenanceLog() {
  const payload = {
    equipment_id: document.getElementById('maint-equip-id').value,
    result: document.getElementById('maint-result').value.trim(),
    passed: document.getElementById('maint-pass').checked,
    notes: document.getElementById('maint-notes').value.trim(),
  };
  try {
    await api.post('/pro-hospital/equipment/maintenance', payload);
    showToast('Maintenance logged');
    hideMaintenanceModal();
    loadEquipment();
  } catch(e) { showToast(e.message, 'error'); }
}

// ── Financials ────────────────────────────────────────────────────────────────

async function loadHospitalFinancials() {
  const el = document.getElementById('hosp-financials');
  if (!el) return;
  el.innerHTML = '<p style="color:var(--text-tertiary);padding:20px">Loading…</p>';
  try {
    const data = await api.get('/pro-hospital/financials', { bust: true });
    const months = data.months || data || [];
    const occupancy = (parseFloat(data.bed_occupancy_rate) || 0).toFixed(1);
    const max = Math.max(...months.map(m => parseFloat(m.amount)||0), 1);
    el.innerHTML = `
      <div class="stats-grid" style="margin-bottom:20px">
        <div class="stat-card"><div><div class="value" style="font-variant-numeric:tabular-nums">${occupancy}%</div><div class="label">Bed Occupancy</div></div></div>
      </div>
      <h4 style="margin:0 0 12px">Monthly Revenue</h4>
      <div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(60px,1fr));gap:12px;align-items:end;min-height:140px;padding:0 0 8px">
        ${months.map(m => {
          const pct = ((parseFloat(m.amount)||0) / max * 100).toFixed(1);
          return `<div style="display:flex;flex-direction:column;align-items:center;gap:4px">
            <span style="font-size:11px;color:var(--text-secondary);font-variant-numeric:tabular-nums">$${(parseFloat(m.amount)||0).toFixed(0)}</span>
            <div style="width:100%;background:var(--primary);border-radius:4px 4px 0 0;height:${pct}%;min-height:4px"></div>
            <span style="font-size:11px;color:var(--text-tertiary)">${m.month || m.label || ''}</span>
          </div>`;
        }).join('')}
      </div>`;
  } catch(e) { el.innerHTML = `<p style="color:var(--error);padding:20px">${e.message}</p>`; }
}

// ── Init ──────────────────────────────────────────────────────────────────────

document.addEventListener('DOMContentLoaded', () => {
  checkProAccess();
  document.querySelectorAll('[data-pro-tab]').forEach(btn => {
    btn.addEventListener('click', e => {
      e.preventDefault();
      const target = btn.dataset.proTab;
      document.querySelectorAll('[data-pro-tab]').forEach(b => b.classList.remove('active'));
      btn.classList.add('active');
      document.querySelectorAll('.sidebar nav a').forEach(l => l.classList.remove('active'));
      document.querySelectorAll('main > section').forEach(s => s.style.display = 'none');
      const pane = document.getElementById(`pro-pane-${target}`);
      if (pane) pane.style.display = '';
      if (target === 'beds') loadBeds();
      else if (target === 'shifts') loadShifts();
      else if (target === 'or-rooms') loadORRooms();
      else if (target === 'equipment') loadEquipment();
      else if (target === 'financials') loadHospitalFinancials();
      else if (target === 'billing') initBilling();
    });
  });
});
