// pro-staff.js — Pro feature tabs for the Staff dashboard

async function checkProAccess() {
  try {
    // /users/profile resolves subscription_tier for staff from the subscriptions
    // table (same source middleware/premium.js gates /pro-staff/* on).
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

// ── Tasks ─────────────────────────────────────────────────────────────────────

function taskPriorityBadge(priority) {
  const map = { high: ['#fee2e2','#991b1b'], medium: ['#fef3c7','#92400e'], low: ['#f3f4f6','#374151'] };
  const [bg, color] = map[priority] || ['#f3f4f6','#374151'];
  return `<span style="background:${bg};color:${color};font-size:11px;padding:2px 8px;border-radius:4px;font-weight:600">${priority||'normal'}</span>`;
}

async function loadTasks() {
  const columns = { open: document.getElementById('tasks-open'), in_progress: document.getElementById('tasks-in-progress'), done: document.getElementById('tasks-done') };
  Object.values(columns).forEach(el => { if(el) el.innerHTML = '<p style="color:var(--text-tertiary);font-size:13px;padding:8px">Loading…</p>'; });
  try {
    const data = await api.get('/pro-staff/tasks', { bust: true });
    const list = data.tasks || data || [];
    const grouped = { open: [], in_progress: [], done: [] };
    list.forEach(t => { const k = t.status in grouped ? t.status : 'open'; grouped[k].push(t); });
    Object.entries(grouped).forEach(([status, tasks]) => {
      const el = columns[status];
      if (!el) return;
      el.innerHTML = tasks.length ? tasks.map(t => `
        <div style="background:var(--surface);border:1px solid var(--border);border-radius:var(--radius);padding:12px;margin-bottom:8px">
          <div style="font-weight:600;margin-bottom:6px;font-size:14px">${t.title}</div>
          <div style="display:flex;gap:6px;flex-wrap:wrap;margin-bottom:8px">
            ${taskPriorityBadge(t.priority)}
            ${t.due_date ? `<span style="font-size:11px;color:var(--text-tertiary)">Due ${formatDate(t.due_date)}</span>` : ''}
          </div>
          ${t.assigned_to ? `<div style="font-size:12px;color:var(--text-secondary);margin-bottom:8px">Assigned: ${t.assigned_to}</div>` : ''}
          <div style="display:flex;gap:6px;flex-wrap:wrap">
            ${status !== 'in_progress' ? `<button class="btn btn-sm btn-outline" style="font-size:11px" onclick="moveTask('${t.id}','in_progress')">→ In Progress</button>` : ''}
            ${status !== 'done' ? `<button class="btn btn-sm btn-outline" style="font-size:11px" onclick="moveTask('${t.id}','done')">→ Done</button>` : ''}
            ${status !== 'open' ? `<button class="btn btn-sm btn-outline" style="font-size:11px" onclick="moveTask('${t.id}','open')">→ Open</button>` : ''}
          </div>
        </div>`).join('') : '<p style="color:var(--text-tertiary);font-size:13px;padding:8px 0">Empty</p>';
    });
  } catch(e) {
    Object.values(columns).forEach(el => { if(el) el.innerHTML = `<p style="color:var(--error);font-size:13px;padding:8px">${e.message}</p>`; });
  }
}

async function moveTask(id, status) {
  try { await api.put(`/pro-staff/tasks/${id}`, { status }); loadTasks(); }
  catch(e) { showToast(e.message, 'error'); }
}

function showTaskModal() {
  ['task-title','task-assigned','task-due','task-desc'].forEach(id => { const el = document.getElementById(id); if(el) el.value=''; });
  document.getElementById('task-priority').value = 'medium';
  document.getElementById('task-modal').style.display = 'flex';
}
function hideTaskModal() { document.getElementById('task-modal').style.display = 'none'; }

async function saveTask() {
  const title = document.getElementById('task-title').value.trim();
  if (!title) { showToast('Title required', 'error'); return; }
  const payload = {
    title,
    assigned_to: document.getElementById('task-assigned').value.trim() || null,
    priority: document.getElementById('task-priority').value,
    due_date: document.getElementById('task-due').value || null,
    description: document.getElementById('task-desc').value.trim(),
    status: 'open',
  };
  try {
    await api.post('/pro-staff/tasks', payload);
    showToast('Task created');
    hideTaskModal();
    loadTasks();
  } catch(e) { showToast(e.message, 'error'); }
}

// ── My Shifts ─────────────────────────────────────────────────────────────────

async function loadMyShifts() {
  const el = document.getElementById('my-shifts-container');
  if (!el) return;
  el.innerHTML = '<p style="color:var(--text-tertiary);padding:20px">Loading…</p>';
  try {
    const data = await api.get('/pro-staff/my-shifts', { bust: true });
    const list = data.shifts || data || [];
    if (!list.length) { el.innerHTML = '<p style="color:var(--text-tertiary);padding:20px">No shifts scheduled.</p>'; return; }
    const days = ['Mon','Tue','Wed','Thu','Fri','Sat','Sun'];
    el.innerHTML = `<div style="overflow-x:auto"><table style="width:100%;border-collapse:collapse;font-size:13px">
      <thead><tr>
        <th style="padding:8px;text-align:left;border-bottom:2px solid var(--border)">Date</th>
        <th style="padding:8px;text-align:left;border-bottom:2px solid var(--border)">Day</th>
        <th style="padding:8px;text-align:left;border-bottom:2px solid var(--border)">Start</th>
        <th style="padding:8px;text-align:left;border-bottom:2px solid var(--border)">End</th>
        <th style="padding:8px;text-align:left;border-bottom:2px solid var(--border)">Department</th>
        <th style="padding:8px;text-align:left;border-bottom:2px solid var(--border)">Role</th>
      </tr></thead>
      <tbody>${list.map(s => `<tr>
        <td style="padding:8px;border-bottom:1px solid var(--border)">${formatDate(s.shift_date)}</td>
        <td style="padding:8px;border-bottom:1px solid var(--border)">${s.shift_date ? new Date(s.shift_date).toLocaleDateString('en-US',{weekday:'short'}) : '—'}</td>
        <td style="padding:8px;border-bottom:1px solid var(--border);font-variant-numeric:tabular-nums">${s.start_time || '—'}</td>
        <td style="padding:8px;border-bottom:1px solid var(--border);font-variant-numeric:tabular-nums">${s.end_time || '—'}</td>
        <td style="padding:8px;border-bottom:1px solid var(--border)">${s.department || '—'}</td>
        <td style="padding:8px;border-bottom:1px solid var(--border)">${s.role || '—'}</td>
      </tr>`).join('')}</tbody>
    </table></div>`;
  } catch(e) { el.innerHTML = `<p style="color:var(--error);padding:20px">${e.message}</p>`; }
}

// ── Performance ───────────────────────────────────────────────────────────────

async function loadPerformance() {
  const el = document.getElementById('perf-container');
  if (!el) return;
  el.innerHTML = '<p style="color:var(--text-tertiary);padding:20px">Loading…</p>';
  try {
    const data = await api.get('/pro-staff/performance', { bust: true });
    const total = data.total_assigned || 0;
    const done = data.tasks_done || 0;
    const rate = total > 0 ? ((done / total) * 100).toFixed(1) : '0.0';
    const byStatus = data.by_status || {};
    el.innerHTML = `
      <div class="stats-grid" style="margin-bottom:20px">
        <div class="stat-card"><div><div class="value" style="font-variant-numeric:tabular-nums">${total}</div><div class="label">Total Assigned</div></div></div>
        <div class="stat-card"><div><div class="value" style="font-variant-numeric:tabular-nums">${rate}%</div><div class="label">Completion Rate</div></div></div>
        <div class="stat-card"><div><div class="value" style="font-variant-numeric:tabular-nums">${done}</div><div class="label">Completed</div></div></div>
      </div>
      <h4 style="margin:0 0 12px">Tasks by Status</h4>
      ${Object.entries(byStatus).map(([status, count]) => {
        const pct = total > 0 ? (count / total * 100).toFixed(1) : 0;
        return `<div style="margin-bottom:10px">
          <div style="display:flex;justify-content:space-between;font-size:13px;margin-bottom:4px">
            <span style="text-transform:capitalize">${status.replace(/_/g,' ')}</span>
            <span style="font-variant-numeric:tabular-nums">${count}</span>
          </div>
          <div style="background:var(--border);border-radius:4px;height:8px"><div style="background:var(--primary);width:${pct}%;height:100%;border-radius:4px"></div></div>
        </div>`;
      }).join('')}`;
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
      if (target === 'tasks') loadTasks();
      else if (target === 'my-shifts') loadMyShifts();
      else if (target === 'performance') loadPerformance();
      else if (target === 'billing') initBilling();
    });
  });
});
