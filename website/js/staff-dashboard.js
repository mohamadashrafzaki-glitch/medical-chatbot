if (!api.isLoggedIn()) { window.location.href = '/login'; }
else { const _u = api.getUser(); if (!_u || _u.role !== 'staff') api.logout(); }

const _loaded = {};
document.querySelectorAll('.sidebar nav a[data-tab]').forEach(a => {
  a.addEventListener('click', e => {
    e.preventDefault();
    document.querySelectorAll('.sidebar nav a').forEach(l => l.classList.remove('active'));
    a.classList.add('active');
    document.querySelectorAll('main > section').forEach(s => s.style.display = 'none');
    document.getElementById(`tab-${a.dataset.tab}`).style.display = 'block';
    if (a.dataset.tab === 'tasks' && !_loaded.tasks)   { loadTasks();    _loaded.tasks = true; }
    if (a.dataset.tab === 'patients' && !_loaded.patients) { loadPatients(); _loaded.patients = true; }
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
          <td>${htmlEscape(a.patient_first) || ''} ${htmlEscape(a.patient_last) || ''}</td>
          <td>${formatDate(a.appointment_date)}</td>
          <td>${htmlEscape(a.start_time) || ''}</td>
          <td>${htmlEscape(a.appointment_type) || 'Consultation'}</td>
          <td><span class="badge badge-${a.status === 'confirmed' ? 'success' : a.status === 'pending' ? 'warning' : 'info'}">${htmlEscape(a.status)}</span></td>
        </tr>`).join('');
  } catch (e) { console.error(e); }
}

async function loadTasks() {
  const tb = document.getElementById('tasks-tbody');
  tb.innerHTML = Array.from({ length: 3 }, () =>
    `<tr class="sk-row">${Array.from({ length: 5 }, () => `<td><span class="sk sk-text" style="width:80px"></span></td>`).join('')}</tr>`
  ).join('');
  try {
    const { tasks = [] } = (await api.get('/staff/me/tasks')) || {};
    tb.innerHTML = tasks.length === 0
      ? '<tr><td colspan="5" style="text-align:center;padding:24px;color:var(--text-secondary)">No tasks.</td></tr>'
      : tasks.map(t => {
          const priorityColor = t.priority === 'high' ? 'danger' : t.priority === 'medium' ? 'warning' : 'info';
          const due = t.due_at ? formatDate(t.due_at.slice(0, 10)) : '—';
          return `<tr>
            <td>${htmlEscape(t.title)}</td>
            <td>${htmlEscape(t.contact_name) || '—'}</td>
            <td><span class="badge badge-${priorityColor}">${htmlEscape(t.priority)}</span></td>
            <td>${due}</td>
            <td><span class="badge ${t.done ? 'badge-success' : 'badge-warning'}">${t.done ? 'Done' : 'Open'}</span></td>
          </tr>`;
        }).join('');
  } catch (e) {
    tb.innerHTML = '<tr><td colspan="5" style="text-align:center;padding:24px;color:var(--text-secondary)">Failed to load tasks.</td></tr>';
  }
}

async function loadPatients() {
  const tb = document.getElementById('patients-tbody');
  tb.innerHTML = Array.from({ length: 3 }, () =>
    `<tr class="sk-row">${Array.from({ length: 3 }, () => `<td><span class="sk sk-text" style="width:100px"></span></td>`).join('')}</tr>`
  ).join('');
  try {
    const { patients = [] } = (await api.get('/staff/me/patients')) || {};
    tb.innerHTML = patients.length === 0
      ? '<tr><td colspan="3" style="text-align:center;padding:24px;color:var(--text-secondary)">No patients found.</td></tr>'
      : patients.map(p => `<tr>
          <td>${htmlEscape(p.first_name) || ''} ${htmlEscape(p.last_name) || ''}</td>
          <td>${htmlEscape(p.email) || '—'}</td>
          <td>${p.last_visit ? formatDate(p.last_visit.slice(0, 10)) : '—'}</td>
        </tr>`).join('');
  } catch (e) {
    tb.innerHTML = '<tr><td colspan="3" style="text-align:center;padding:24px;color:var(--text-secondary)">Failed to load patients.</td></tr>';
  }
}

loadProfile();
loadAppointments();
