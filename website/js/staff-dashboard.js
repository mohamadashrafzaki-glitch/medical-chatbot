if (!api.isLoggedIn()) { window.location.href = '/login'; }
else { const _u = api.getUser(); if (!_u || _u.role !== 'staff') api.logout(); }

document.querySelectorAll('.sidebar nav a[data-tab]').forEach(a => {
  a.addEventListener('click', e => {
    e.preventDefault();
    document.querySelectorAll('.sidebar nav a').forEach(l => l.classList.remove('active'));
    a.classList.add('active');
    document.querySelectorAll('main > section').forEach(s => s.style.display = 'none');
    document.getElementById(`tab-${a.dataset.tab}`).style.display = 'block';
  });
});

async function loadProfile() {
  try {
    const info = await api.get('/users/profile');
    const name = `${info.first_name || ''} ${info.last_name || ''}`.trim() || 'Staff Member';
    document.getElementById('staff-name').textContent = name;
    document.getElementById('prof-name').textContent = name;
    document.getElementById('prof-email').textContent = info.email || '—';
  } catch (e) { console.error(e); }
}

async function loadAppointments() {
  document.getElementById('appts-tbody').innerHTML = Array.from({ length: 5 }, () =>
    `<tr class="sk-row"><td><span class="sk sk-text" style="width:100px"></span></td><td><span class="sk sk-text" style="width:80px"></span></td><td><span class="sk sk-text" style="width:60px"></span></td><td><span class="sk sk-text" style="width:90px"></span></td><td><span class="sk sk-text" style="width:70px"></span></td></tr>`
  ).join('');
  try {
    const data = await api.get('/appointments');
    document.getElementById('stat-pending').textContent = data.filter(a => a.status === 'pending').length;
    document.getElementById('stat-confirmed').textContent = data.filter(a => a.status === 'confirmed').length;
    document.getElementById('appts-tbody').innerHTML = data.length === 0
      ? '<tr><td colspan="5" style="text-align:center;padding:24px;color:var(--text-secondary)">No appointments.</td></tr>'
      : data.map(a => `<tr>
          <td>${a.patient_first || ''} ${a.patient_last || ''}</td>
          <td>${formatDate(a.appointment_date)}</td>
          <td>${a.start_time || ''}</td>
          <td>${a.appointment_type || 'Consultation'}</td>
          <td><span class="badge badge-${a.status === 'confirmed' ? 'success' : a.status === 'pending' ? 'warning' : 'info'}">${a.status}</span></td>
        </tr>`).join('');
  } catch (e) { console.error(e); }
}

loadProfile();
loadAppointments();
