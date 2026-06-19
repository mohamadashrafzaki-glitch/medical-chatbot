'use strict';

const CRM = { stages: [], contacts: [], tasks: [], analyticsDays: 30, drawerContactId: null };

async function initCrm() {
  if (!api.isLoggedIn()) { window.location.href = '/login.html'; return; }
  const user = api.getUser();
  if (!user) { window.location.href = '/login.html'; return; }
  const role = user.role || '';
  // Pro-only workspace: block direct page access for non-premium tiers.
  try {
    const profile = await crmApiGet('/api/users/profile');
    if ((profile.subscription_tier || 'basic') !== 'premium') {
      window.location.href = role ? `/dashboard/${role}.html` : '/login.html';
      return;
    }
  } catch (e) {
    window.location.href = role ? `/dashboard/${role}.html` : '/login.html';
    return;
  }
  document.getElementById('crm-role-label').textContent =
    role.charAt(0).toUpperCase() + role.slice(1) + ' · PRO';
  await crmLoadStages();
  crmSwitchView('pipeline');
}

const VIEW_TITLES = { pipeline: 'Pipeline', contacts: 'Contacts', tasks: 'Tasks', analytics: 'Analytics' };

function crmSwitchView(view) {
  document.querySelectorAll('.crm-view').forEach(el => el.classList.remove('active'));
  document.querySelectorAll('.crm-nav-item').forEach(el => el.classList.remove('active'));
  document.getElementById('view-' + view)?.classList.add('active');
  document.querySelector('.crm-nav-item[data-view="' + view + '"]')?.classList.add('active');
  document.getElementById('crm-view-title').textContent = VIEW_TITLES[view] || view;
  const actions = document.getElementById('crm-topbar-actions');
  if (view === 'pipeline') {
    actions.innerHTML = '<button class="toolbar-btn toolbar-btn-primary" onclick="crmOpenAddContact()">+ Add Contact</button><button class="toolbar-btn" onclick="crmOpenImportCsv()">⬆ Import CSV</button>';
  } else if (view === 'tasks') {
    actions.innerHTML = '<button class="toolbar-btn toolbar-btn-primary" onclick="crmOpenAddTask()">+ Add Task</button>';
  } else { actions.innerHTML = ''; }
  if (view === 'pipeline') crmLoadPipeline();
  else if (view === 'contacts') crmLoadContacts();
  else if (view === 'tasks') crmLoadTasks();
  else if (view === 'analytics') crmLoadAnalytics();
}

async function crmLoadStages() {
  try {
    const data = await crmApiGet('/api/crm/stages');
    CRM.stages = data.stages || [];
    const sel = document.getElementById('filter-stage');
    if (sel) CRM.stages.forEach(s => {
      const opt = document.createElement('option');
      opt.value = s.stage_key; opt.textContent = s.label; sel.appendChild(opt);
    });
  } catch (e) {
    if (e?.status === 403) {
      document.querySelector('.crm-main').innerHTML = '<div style="display:flex;align-items:center;justify-content:center;height:100%;flex-direction:column;gap:12px"><div style="font-size:32px">🔒</div><div style="font-size:16px;font-weight:600;color:var(--text)">Pro Subscription Required</div><div style="font-size:13px;color:var(--text-secondary)">Upgrade to access the full CRM workspace.</div></div>';
    }
  }
}

async function crmLoadPipeline() {
  try {
    const data = await crmApiGet('/api/crm/contacts?limit=200');
    CRM.contacts = data.contacts || [];
    renderKanban();
  } catch (e) { console.error('Pipeline load failed', e); }
}

function renderKanban() {
  const board = document.getElementById('kanban-board');
  const byStage = {};
  CRM.stages.forEach(s => { byStage[s.stage_key] = []; });
  CRM.contacts.forEach(c => { if (!byStage[c.pipeline_stage]) byStage[c.pipeline_stage] = []; byStage[c.pipeline_stage].push(c); });
  board.innerHTML = CRM.stages.map(stage => {
    const cards = byStage[stage.stage_key] || [];
    return '<div class="kanban-col" style="--col-color:' + stage.color + '" id="col-' + stage.stage_key + '" ondragover="event.preventDefault();this.classList.add(\'drop-target\')" ondragleave="this.classList.remove(\'drop-target\')" ondrop="crmDropCard(event,\'' + stage.stage_key + '\')">' +
      '<div class="kanban-col-header"><span class="kanban-col-title">' + escHtml(stage.label) + '</span><span class="kanban-col-count">' + cards.length + '</span></div>' +
      '<div class="kanban-col-body">' + cards.map(kanbanCard).join('') +
      '<div class="kanban-col-add" onclick="crmOpenAddContact(\'' + stage.stage_key + '\')">+ Add</div></div></div>';
  }).join('');
}

function kanbanCard(c) {
  const last = c.last_activity ? 'Last: ' + relativeDate(c.last_activity) : 'Added: ' + relativeDate(c.created_at);
  const tags = (c.tags || []).map(t => '<span class="kanban-tag">' + escHtml(t) + '</span>').join('');
  const app = c.app_user_id ? '<span class="kanban-badge-app">app user</span>' : '';
  return '<div class="kanban-card" draggable="true" id="card-' + c.id + '" ondragstart="crmDragStart(event,\'' + c.id + '\')" ondragend="event.target.classList.remove(\'dragging\')" onclick="crmOpenDrawer(\'' + c.id + '\')">' +
    '<div class="kanban-card-name">' + escHtml(c.full_name) + '</div>' +
    '<div class="kanban-card-meta">' + last + '</div>' +
    (tags || app ? '<div class="kanban-card-tags">' + tags + app + '</div>' : '') + '</div>';
}

let _dragId = null;
function crmDragStart(event, id) { _dragId = id; event.target.classList.add('dragging'); event.dataTransfer.effectAllowed = 'move'; }
async function crmDropCard(event, stageKey) {
  event.preventDefault(); event.currentTarget.classList.remove('drop-target');
  if (!_dragId) return; const id = _dragId; _dragId = null;
  try { await crmApiPut('/api/crm/contacts/' + id + '/stage', { stage_key: stageKey }); await crmLoadPipeline(); }
  catch (e) { alert(e?.error || 'Failed to move contact'); }
}

let _searchTimer = null;
function crmContactsSearch() { clearTimeout(_searchTimer); _searchTimer = setTimeout(crmLoadContacts, 300); }

async function crmLoadContacts() {
  try {
    const q = document.getElementById('contacts-search')?.value || '';
    const stage = document.getElementById('filter-stage')?.value || '';
    const source = document.getElementById('filter-source')?.value || '';
    const p = new URLSearchParams({ limit: 100 });
    if (q) p.set('search', q); if (stage) p.set('stage', stage); if (source) p.set('source', source);
    const data = await crmApiGet('/api/crm/contacts?' + p);
    CRM.contacts = data.contacts || [];
    renderContactsTable(CRM.contacts);
  } catch (e) { console.error('Contacts load failed', e); }
}

function renderContactsTable(contacts) {
  const tbody = document.getElementById('contacts-tbody');
  if (!tbody) return;
  if (!contacts.length) { tbody.innerHTML = '<tr><td colspan="6" style="text-align:center;color:var(--text-secondary);padding:30px">No contacts found</td></tr>'; return; }
  const sm = Object.fromEntries(CRM.stages.map(s => [s.stage_key, s]));
  tbody.innerHTML = contacts.map(c => {
    const s = sm[c.pipeline_stage];
    const pill = s ? '<span class="stage-pill" style="background:' + s.color + '22;color:' + s.color + '">' + escHtml(s.label) + '</span>' : '<span class="stage-pill">' + escHtml(c.pipeline_stage) + '</span>';
    return '<tr onclick="crmOpenDrawer(\'' + c.id + '\')">' +
      '<td style="font-weight:600">' + escHtml(c.full_name) + (c.app_user_id ? ' <span class="kanban-badge-app">app</span>' : '') + '</td>' +
      '<td>' + escHtml(c.phone || '—') + '</td><td>' + pill + '</td>' +
      '<td style="text-transform:capitalize">' + escHtml(c.source || 'manual') + '</td>' +
      '<td>' + (c.last_activity ? relativeDate(c.last_activity) : '—') + '</td>' +
      '<td>' + formatDate(c.created_at) + '</td></tr>';
  }).join('');
}

async function crmOpenDrawer(contactId) {
  CRM.drawerContactId = contactId;
  document.getElementById('drawer-overlay').classList.add('open');
  document.getElementById('contact-drawer').classList.add('open');
  document.getElementById('drawer-name').textContent = 'Loading…';
  document.getElementById('drawer-body').innerHTML = 'Loading…';
  try {
    const data = await crmApiGet('/api/crm/contacts/' + contactId);
    const c = data.contact;
    const sm = Object.fromEntries(CRM.stages.map(s => [s.stage_key, s]));
    const stage = sm[c.pipeline_stage];
    document.getElementById('drawer-name').textContent = c.full_name;
    document.getElementById('drawer-stage').textContent = stage ? stage.label : c.pipeline_stage;
    const interactions = data.interactions || [];
    const tasks = data.tasks || [];
    document.getElementById('drawer-body').innerHTML =
      '<div class="drawer-section"><div class="drawer-section-title">Contact Info</div><div style="font-size:12px;color:var(--text);line-height:2">' +
      (c.phone ? '📞 ' + escHtml(c.phone) + '<br>' : '') +
      (c.email ? '✉ ' + escHtml(c.email) + '<br>' : '') +
      (c.tags?.length ? '🏷 ' + c.tags.map(t => escHtml(t)).join(', ') + '<br>' : '') +
      (c.notes ? '📝 ' + escHtml(c.notes) : '') + '</div></div>' +
      '<div class="drawer-section"><div class="drawer-section-title">Open Tasks (' + tasks.length + ')</div>' +
      (tasks.length ? tasks.map(t => '<div class="task-item"><input type="checkbox" onchange="crmToggleTask(\'' + t.id + '\',this.checked)"><span class="task-priority-' + t.priority + '">' + escHtml(t.title) + '</span>' + (t.auto_created ? '<span class="auto-badge">⚡</span>' : '') + (t.due_at ? '<span style="font-size:10px;color:var(--text-secondary)">' + formatDate(t.due_at) + '</span>' : '') + '</div>').join('') : '<div style="font-size:12px;color:var(--text-secondary)">No open tasks</div>') + '</div>' +
      '<div class="drawer-section"><div class="drawer-section-title" style="display:flex;justify-content:space-between;align-items:center"><span>Interactions</span><button class="toolbar-btn" style="padding:3px 8px;font-size:11px" onclick="crmOpenLogInteraction(\'' + c.id + '\')">+ Log</button></div>' +
      (interactions.length ? interactions.slice(0, 20).map(i => '<div class="interaction-item"><span class="interaction-type">' + i.type + '</span><span style="color:var(--text)">' + escHtml(i.notes || '') + '</span>' + (i.type === 'revenue' && i.metadata?.amount ? '<span style="color:#10b981;font-weight:600"> $' + parseFloat(i.metadata.amount).toFixed(2) + '</span>' : '') + '<div style="color:var(--text-secondary);font-size:10px;margin-top:2px">' + formatDate(i.logged_at) + '</div></div>').join('') : '<div style="font-size:12px;color:var(--text-secondary)">No interactions yet</div>') + '</div>';
  } catch (e) { document.getElementById('drawer-body').innerHTML = '<div style="color:#ef4444">Failed to load contact</div>'; }
}

function crmCloseDrawer() { document.getElementById('drawer-overlay').classList.remove('open'); document.getElementById('contact-drawer').classList.remove('open'); CRM.drawerContactId = null; }
async function crmToggleTask(taskId, done) { try { await crmApiPut('/api/crm/tasks/' + taskId, { done }); if (CRM.drawerContactId) await crmOpenDrawer(CRM.drawerContactId); } catch (e) { console.error(e); } }

let _addContactDefaultStage = null;
function crmOpenAddContact(stageKey) {
  _addContactDefaultStage = stageKey || null;
  ['new-contact-name','new-contact-phone','new-contact-email','new-contact-tags','new-contact-notes'].forEach(id => { const el = document.getElementById(id); if (el) el.value = ''; });
  document.getElementById('modal-add-contact').classList.add('open');
}

async function crmSubmitAddContact() {
  const full_name = document.getElementById('new-contact-name').value.trim();
  if (!full_name) { alert('Name is required'); return; }
  const tags = document.getElementById('new-contact-tags').value.split(',').map(t => t.trim()).filter(Boolean);
  try {
    await crmApiPost('/api/crm/contacts', { full_name, phone: document.getElementById('new-contact-phone').value.trim() || undefined, email: document.getElementById('new-contact-email').value.trim() || undefined, notes: document.getElementById('new-contact-notes').value.trim() || undefined, tags, pipeline_stage: _addContactDefaultStage || undefined });
    crmCloseModal('modal-add-contact'); crmLoadPipeline(); crmLoadContacts();
  } catch (e) {
    if (e?.status === 409) alert('Duplicate: contact with this phone/email already exists (id: ' + e?.existing_id + ')');
    else alert(e?.error || 'Failed to add contact');
  }
}

function crmOpenImportCsv() { document.getElementById('csv-file-input').value = ''; document.getElementById('csv-result').innerHTML = ''; document.getElementById('modal-import-csv').classList.add('open'); }
async function crmSubmitImportCsv() {
  const file = document.getElementById('csv-file-input').files[0];
  if (!file) { alert('Select a CSV file'); return; }
  const fd = new FormData(); fd.append('file', file);
  try {
    // Multipart upload — must use raw fetch; ApiClient only handles JSON.
    const doImport = async () => {
      const ctrl = new AbortController();
      const tid = setTimeout(() => ctrl.abort(), 12000);
      try {
        return await fetch('/api/crm/contacts/import', { method: 'POST', headers: { Authorization: 'Bearer ' + api.getToken() }, body: fd, signal: ctrl.signal });
      } finally { clearTimeout(tid); }
    };
    let res = await doImport();
    // Raw fetch bypasses ApiClient's 401 auto-refresh — retry once after refresh
    if (res.status === 401 && await api.ensureFreshToken()) res = await doImport();
    const data = await res.json();
    if (!res.ok) { document.getElementById('csv-result').innerHTML = '<span style="color:#ef4444">' + escHtml(data.error || 'Import failed') + '</span>'; return; }
    const errHtml = data.errors?.length ? '<br>Errors: ' + data.errors.map(e => 'Row ' + e.row + ': ' + escHtml(e.reason)).join(', ') : '';
    document.getElementById('csv-result').innerHTML = '<span style="color:#10b981">Imported: ' + data.imported + ', Skipped: ' + data.skipped + errHtml + '</span>';
    crmLoadPipeline(); crmLoadContacts();
  } catch (e) { document.getElementById('csv-result').innerHTML = '<span style="color:#ef4444">Network error</span>'; }
}

function crmOpenLogInteraction(contactId) {
  document.getElementById('log-interaction-contact-id').value = contactId;
  document.getElementById('log-interaction-type').value = 'call';
  document.getElementById('log-interaction-notes').value = '';
  document.getElementById('log-interaction-amount').value = '';
  document.getElementById('log-revenue-group').style.display = 'none';
  document.getElementById('modal-log-interaction').classList.add('open');
}
async function crmSubmitLogInteraction() {
  const contactId = document.getElementById('log-interaction-contact-id').value;
  const type = document.getElementById('log-interaction-type').value;
  const notes = document.getElementById('log-interaction-notes').value.trim();
  const amount = document.getElementById('log-interaction-amount').value;
  const metadata = type === 'revenue' && amount ? { amount: parseFloat(amount), currency: 'USD' } : {};
  try { await crmApiPost('/api/crm/contacts/' + contactId + '/interactions', { type, notes, metadata }); crmCloseModal('modal-log-interaction'); if (CRM.drawerContactId === contactId) await crmOpenDrawer(contactId); }
  catch (e) { alert(e?.error || 'Failed to log interaction'); }
}

function crmCloseModal(id) { document.getElementById(id)?.classList.remove('open'); }

async function crmLoadTasks() {
  try {
    const priority = document.getElementById('filter-priority')?.value || '';
    const p = new URLSearchParams({ done: 'false' }); if (priority) p.set('priority', priority);
    const data = await crmApiGet('/api/crm/tasks?' + p);
    CRM.tasks = data.tasks || []; renderTasksView(CRM.tasks);
  } catch (e) { console.error('Tasks load failed', e); }
}

function renderTasksView(tasks) {
  const container = document.getElementById('tasks-container');
  if (!container) return;
  const now = Date.now();
  const today = new Date(); today.setHours(0,0,0,0);
  const todayEnd = new Date(today); todayEnd.setDate(today.getDate() + 1);
  const weekEnd = new Date(today); weekEnd.setDate(today.getDate() + 7);
  const groups = { overdue: [], today: [], week: [], later: [] };
  tasks.forEach(t => {
    if (!t.due_at) { groups.later.push(t); return; }
    const d = new Date(t.due_at);
    if (d < today) groups.overdue.push(t);
    else if (d < todayEnd) groups.today.push(t);
    else if (d < weekEnd) groups.week.push(t);
    else groups.later.push(t);
  });
  const renderGroup = (label, items, overdue) => {
    if (!items.length) return '';
    return '<div class="tasks-group"><div class="tasks-group-title' + (overdue ? ' overdue' : '') + '">' + label + ' (' + items.length + ')</div>' +
      items.map(t => '<div class="task-row' + (t.done ? ' done' : '') + '" id="task-row-' + t.id + '"><input type="checkbox" ' + (t.done ? 'checked' : '') + ' onchange="crmToggleTaskRow(\'' + t.id + '\',this.checked)"><div class="task-row-title">' + escHtml(t.title) + (t.auto_created ? ' <span class="auto-badge">⚡</span>' : '') + '</div><div class="task-row-meta">' + escHtml(t.contact_name || '') + '<span class="task-priority-' + t.priority + '" style="margin-left:6px">● ' + t.priority + '</span>' + (t.due_at ? '<span style="margin-left:6px">' + formatDate(t.due_at) + '</span>' : '') + '</div></div>').join('') + '</div>';
  };
  container.innerHTML = renderGroup('Overdue', groups.overdue, true) + renderGroup('Today', groups.today) + renderGroup('This Week', groups.week) + renderGroup('Later', groups.later) || '<div style="text-align:center;padding:40px;color:var(--text-secondary)">No open tasks</div>';
}

async function crmToggleTaskRow(taskId, done) {
  try { await crmApiPut('/api/crm/tasks/' + taskId, { done }); document.getElementById('task-row-' + taskId)?.classList.toggle('done', done); }
  catch (e) { console.error(e); }
}

function crmOpenAddTask() {
  const title = prompt('Task title:'); if (!title) return;
  const contactId = prompt('Contact ID:'); if (!contactId) { alert('Contact ID required'); return; }
  crmApiPost('/api/crm/tasks', { contact_id: contactId, title }).then(() => crmLoadTasks()).catch(e => alert(e?.error || 'Failed'));
}

function crmSetDays(days, btn) {
  document.querySelectorAll('.date-btn').forEach(b => b.classList.remove('active'));
  btn.classList.add('active'); CRM.analyticsDays = days; crmLoadAnalytics();
}

async function crmLoadAnalytics() {
  try {
    const data = await crmApiGet('/api/crm/analytics?days=' + CRM.analyticsDays);
    const total = (data.stage_distribution || []).reduce((s, r) => s + parseInt(r.count), 0);
    const tc = data.task_completion || {};
    document.getElementById('analytics-metrics').innerHTML =
      '<div class="metric-card"><div class="metric-label">Total Contacts</div><div class="metric-value">' + total + '</div></div>' +
      '<div class="metric-card"><div class="metric-label">Task Completion</div><div class="metric-value">' + (tc.rate ?? 0) + '%</div></div>' +
      '<div class="metric-card"><div class="metric-label">Revenue (' + data.period_days + 'd)</div><div class="metric-value">$' + (data.revenue_total || 0).toLocaleString('en', {maximumFractionDigits:0}) + '</div></div>' +
      '<div class="metric-card"><div class="metric-label">Interactions (' + data.period_days + 'd)</div><div class="metric-value">' + (data.interactions_by_type || []).reduce((s, r) => s + parseInt(r.count), 0) + '</div></div>';
    const dist = data.stage_distribution || [];
    const max = Math.max(...dist.map(r => parseInt(r.count)), 1);
    document.getElementById('analytics-funnel').innerHTML = CRM.stages.map(stage => {
      const row = dist.find(r => r.pipeline_stage === stage.stage_key);
      const count = row ? parseInt(row.count) : 0;
      return '<div class="funnel-bar-row"><div class="funnel-bar-label">' + escHtml(stage.label) + '</div><div class="funnel-bar-track"><div class="funnel-bar-fill" style="width:' + Math.round(count/max*100) + '%;background:' + stage.color + '"></div></div><div class="funnel-bar-count">' + count + '</div></div>';
    }).join('');
  } catch (e) { console.error('Analytics load failed', e); }
}

function escHtml(s) { if (!s) return ''; return String(s).replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;').replace(/"/g,'&quot;').replace(/'/g,'&#39;'); }
function relativeDate(iso) { if (!iso) return '—'; const d = Math.floor((Date.now() - new Date(iso).getTime()) / 86400000); return d === 0 ? 'Today' : d === 1 ? 'Yesterday' : d < 30 ? d + 'd ago' : formatDate(iso); }
function formatDate(iso) { if (!iso) return '—'; const [y, mo, day] = iso.split('T')[0].split('-').map(Number); return new Date(y, mo - 1, day).toLocaleDateString('en-US', { month: 'short', day: 'numeric', year: 'numeric' }); }

// Route CRM calls through the shared ApiClient so they get the 12s timeout,
// JWT auto-refresh, and network-error modal for free.
// Strip the leading /api prefix that ApiClient prepends automatically.
function _crmPath(fullPath) { return fullPath.replace(/^\/api/, ''); }
async function crmApiGet(path) {
  const data = await api.request('GET', _crmPath(path));
  if (data === null) throw { status: 401, error: 'Unauthorized' };
  return data;
}
async function crmApiPost(path, body) {
  const data = await api.request('POST', _crmPath(path), body);
  if (data === null) throw { status: 401, error: 'Unauthorized' };
  return data;
}
async function crmApiPut(path, body) {
  const data = await api.request('PUT', _crmPath(path), body);
  if (data === null) throw { status: 401, error: 'Unauthorized' };
  return data;
}

document.addEventListener('DOMContentLoaded', initCrm);
