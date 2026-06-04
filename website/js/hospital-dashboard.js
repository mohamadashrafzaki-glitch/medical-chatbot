if (!api.isLoggedIn()) { window.location.href = '/login'; }
else { const _u = api.getUser(); if (!_u || _u.role !== 'hospital') api.logout(); }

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
  });
});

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
      document.getElementById('prof-city').value = data.city || '';
      document.getElementById('prof-country').value = data.country || '';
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
      <td>${p.first_name || ''} ${p.last_name || ''}</td>
      <td>${p.phone || '—'}</td>
      <td>${formatDate(p.appointment_date)}</td>
      <td>${p.appointment_type || 'Consultation'}</td>
      <td><span class="badge badge-info">${p.status}</span></td>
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

// Expose functions needed by inline HTML handlers
window.saveHospitalProfile = saveHospitalProfile;
window.addDepartment = addDepartment;
