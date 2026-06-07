// pro-lab.js — Pro feature tabs for the Lab dashboard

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

// ── Report Templates ──────────────────────────────────────────────────────────

async function loadReportTemplates() {
  const tbody = document.getElementById('rpt-tmpl-tbody');
  if (!tbody) return;
  tbody.innerHTML = '<tr><td colspan="3" style="text-align:center;padding:20px;color:var(--text-tertiary)">Loading…</td></tr>';
  try {
    const data = await api.get('/pro-lab/report-templates', { bust: true });
    const list = data.templates || data || [];
    if (!list.length) { tbody.innerHTML = '<tr><td colspan="3" style="text-align:center;padding:20px;color:var(--text-tertiary)">No report templates.</td></tr>'; return; }
    tbody.innerHTML = list.map(t => `
      <tr>
        <td style="font-weight:500">${t.test_name}</td>
        <td style="font-variant-numeric:tabular-nums">${(t.fields_schema||[]).length} fields</td>
        <td>
          <button class="btn btn-sm btn-outline" onclick="showRptTmplModal(${JSON.stringify(t).replace(/"/g,'&quot;')})">Edit</button>
          <button class="btn btn-sm btn-outline" style="color:var(--error);margin-left:6px" onclick="deleteRptTmpl('${t.id}')">Delete</button>
        </td>
      </tr>`).join('');
  } catch(e) { tbody.innerHTML = `<tr><td colspan="3" style="text-align:center;padding:20px;color:var(--error)">${e.message}</td></tr>`; }
}

function showRptTmplModal(tmpl) {
  document.getElementById('rpt-tmpl-id').value = tmpl?.id || '';
  document.getElementById('rpt-test-name').value = tmpl?.test_name || '';
  const fieldsList = document.getElementById('rpt-fields-list');
  fieldsList.innerHTML = '';
  (tmpl?.fields_schema || []).forEach(f => addRptField(f.name, f.type));
  if (!tmpl?.fields_schema?.length) addRptField();
  document.getElementById('rpt-tmpl-modal').style.display = 'flex';
}
function hideRptTmplModal() { document.getElementById('rpt-tmpl-modal').style.display = 'none'; }

function addRptField(name = '', type = 'text') {
  const list = document.getElementById('rpt-fields-list');
  const row = document.createElement('div');
  row.style.cssText = 'display:flex;gap:8px;margin-bottom:8px;align-items:center';
  row.innerHTML = `
    <input class="input rpt-field-name" style="flex:1" type="text" placeholder="Field name" value="${name}">
    <select class="input rpt-field-type" style="width:110px">
      ${['text','number','boolean','date'].map(t => `<option value="${t}" ${t===type?'selected':''}>${t}</option>`).join('')}
    </select>
    <button type="button" style="background:none;border:none;cursor:pointer;color:var(--error)" onclick="this.closest('div').remove()">✕</button>`;
  list.appendChild(row);
}

async function saveRptTmpl() {
  const id = document.getElementById('rpt-tmpl-id').value;
  const test_name = document.getElementById('rpt-test-name').value.trim();
  const fields_schema = [];
  document.querySelectorAll('#rpt-fields-list > div').forEach(row => {
    const name = row.querySelector('.rpt-field-name').value.trim();
    const type = row.querySelector('.rpt-field-type').value;
    if (name) fields_schema.push({ name, type });
  });
  if (!test_name) { showToast('Test name required', 'error'); return; }
  try {
    if (id) { await api.put(`/pro-lab/report-templates/${id}`, { test_name, fields_schema }); }
    else { await api.post('/pro-lab/report-templates', { test_name, fields_schema }); }
    showToast('Template saved');
    hideRptTmplModal();
    loadReportTemplates();
  } catch(e) { showToast(e.message, 'error'); }
}

async function deleteRptTmpl(id) {
  if (!confirm('Delete template?')) return;
  try { await api.del(`/pro-lab/report-templates/${id}`); showToast('Deleted'); loadReportTemplates(); }
  catch(e) { showToast(e.message, 'error'); }
}

// ── Equipment & Calibration ───────────────────────────────────────────────────

async function loadLabEquipment() {
  const tbody = document.getElementById('lab-equip-tbody');
  if (!tbody) return;
  tbody.innerHTML = '<tr><td colspan="5" style="text-align:center;padding:20px;color:var(--text-tertiary)">Loading…</td></tr>';
  try {
    const data = await api.get('/pro-lab/equipment', { bust: true });
    const list = data.equipment || data || [];
    const today = new Date();
    if (!list.length) { tbody.innerHTML = '<tr><td colspan="5" style="text-align:center;padding:20px;color:var(--text-tertiary)">No equipment.</td></tr>'; return; }
    tbody.innerHTML = list.map(eq => {
      const overdue = eq.next_calibration_at && new Date(eq.next_calibration_at) < today;
      const statusColor = eq.status === 'calibrated' ? '#d1fae5' : eq.status === 'due' ? '#fef3c7' : '#fee2e2';
      const statusText = eq.status === 'calibrated' ? '#065f46' : eq.status === 'due' ? '#92400e' : '#991b1b';
      return `<tr>
        <td style="font-weight:500">${eq.name}</td>
        <td>${formatDate(eq.last_calibrated_at)}</td>
        <td style="${overdue ? 'color:var(--error);font-weight:600' : ''}">${formatDate(eq.next_calibration_at)}</td>
        <td><span style="background:${statusColor};color:${statusText};font-size:11px;padding:2px 8px;border-radius:4px;font-weight:600">${eq.status || 'unknown'}</span></td>
        <td><button class="btn btn-sm btn-outline" onclick="showCalibModal('${eq.id}','${eq.name}')">Log Calibration</button></td>
      </tr>`;
    }).join('');
  } catch(e) { tbody.innerHTML = `<tr><td colspan="5" style="text-align:center;padding:20px;color:var(--error)">${e.message}</td></tr>`; }
}

function showCalibModal(equipId, equipName) {
  document.getElementById('calib-equip-id').value = equipId;
  document.getElementById('calib-equip-name').textContent = equipName;
  document.getElementById('calib-result').value = '';
  document.getElementById('calib-pass').checked = true;
  document.getElementById('calib-notes').value = '';
  document.getElementById('calib-modal').style.display = 'flex';
}
function hideCalibModal() { document.getElementById('calib-modal').style.display = 'none'; }

async function saveCalibration() {
  const payload = {
    equipment_id: document.getElementById('calib-equip-id').value,
    result: document.getElementById('calib-result').value.trim(),
    passed: document.getElementById('calib-pass').checked,
    notes: document.getElementById('calib-notes').value.trim(),
  };
  try {
    await api.post('/pro-lab/equipment/calibrate', payload);
    showToast('Calibration logged');
    hideCalibModal();
    loadLabEquipment();
  } catch(e) { showToast(e.message, 'error'); }
}

// ── QC Records ────────────────────────────────────────────────────────────────

async function loadQCRecords() {
  const tbody = document.getElementById('qc-tbody');
  if (!tbody) return;
  tbody.innerHTML = '<tr><td colspan="6" style="text-align:center;padding:20px;color:var(--text-tertiary)">Loading…</td></tr>';
  try {
    const data = await api.get('/pro-lab/qc-records', { bust: true });
    const list = data.records || data || [];
    if (!list.length) { tbody.innerHTML = '<tr><td colspan="6" style="text-align:center;padding:20px;color:var(--text-tertiary)">No QC records.</td></tr>'; return; }
    tbody.innerHTML = list.map(q => `
      <tr>
        <td style="font-weight:500">${q.test_name}</td>
        <td style="font-variant-numeric:tabular-nums">${(parseFloat(q.target_value)||0).toFixed(2)}</td>
        <td style="font-variant-numeric:tabular-nums">${(parseFloat(q.min_value)||0).toFixed(2)}</td>
        <td style="font-variant-numeric:tabular-nums">${(parseFloat(q.max_value)||0).toFixed(2)}</td>
        <td style="font-variant-numeric:tabular-nums">${(parseFloat(q.actual_value)||0).toFixed(2)}</td>
        <td><span style="background:${q.passed ? '#d1fae5' : '#fee2e2'};color:${q.passed ? '#065f46' : '#991b1b'};font-size:11px;padding:2px 8px;border-radius:4px;font-weight:600">${q.passed ? 'Pass' : 'Fail'}</span></td>
      </tr>`).join('');
  } catch(e) { tbody.innerHTML = `<tr><td colspan="6" style="text-align:center;padding:20px;color:var(--error)">${e.message}</td></tr>`; }
}

function showQCModal() {
  ['qc-test-name','qc-target','qc-min','qc-max','qc-actual'].forEach(id => { const el = document.getElementById(id); if(el) el.value=''; });
  document.getElementById('qc-modal').style.display = 'flex';
}
function hideQCModal() { document.getElementById('qc-modal').style.display = 'none'; }

async function saveQCRecord() {
  const test_name = document.getElementById('qc-test-name').value.trim();
  const target_value = parseFloat(document.getElementById('qc-target').value);
  const min_value = parseFloat(document.getElementById('qc-min').value);
  const max_value = parseFloat(document.getElementById('qc-max').value);
  const actual_value = parseFloat(document.getElementById('qc-actual').value);
  if (!test_name) { showToast('Test name required', 'error'); return; }
  const passed = actual_value >= min_value && actual_value <= max_value;
  try {
    await api.post('/pro-lab/qc-records', { test_name, target_value, min_value, max_value, actual_value, passed });
    showToast('QC record added');
    hideQCModal();
    loadQCRecords();
  } catch(e) { showToast(e.message, 'error'); }
}

// ── Batch Processing ──────────────────────────────────────────────────────────

function batchStatusBadge(status) {
  const map = { open: ['#dbeafe','#1e40af'], processing: ['#fef3c7','#92400e'], completed: ['#d1fae5','#065f46'] };
  const [bg, color] = map[status] || ['#f3f4f6','#374151'];
  return `<span style="background:${bg};color:${color};font-size:11px;padding:2px 8px;border-radius:4px;font-weight:600">${status}</span>`;
}

let _currentBatchId = null;

async function loadBatches() {
  const el = document.getElementById('batches-list');
  if (!el) return;
  el.innerHTML = '<p style="color:var(--text-tertiary);padding:20px">Loading…</p>';
  try {
    const data = await api.get('/pro-lab/batches', { bust: true });
    const list = data.batches || data || [];
    if (!list.length) { el.innerHTML = '<p style="color:var(--text-tertiary);padding:20px">No batches.</p>'; return; }
    el.innerHTML = list.map(b => `
      <div style="border:1px solid var(--border);border-radius:var(--radius);padding:14px;margin-bottom:10px;cursor:pointer" onclick="toggleBatchSamples('${b.id}')">
        <div style="display:flex;justify-content:space-between;align-items:center">
          <span style="font-weight:600">${b.batch_code || b.id}</span>
          <div style="display:flex;gap:10px;align-items:center">
            <span style="font-size:13px;color:var(--text-secondary);font-variant-numeric:tabular-nums">${b.sample_count||0} samples</span>
            ${batchStatusBadge(b.status)}
            ${b.status !== 'completed' ? `<button class="btn btn-sm btn-primary" onclick="event.stopPropagation();completeBatch('${b.id}')">Complete</button>` : ''}
          </div>
        </div>
        <div id="batch-samples-${b.id}" style="display:none;margin-top:12px;border-top:1px solid var(--border);padding-top:12px"></div>
      </div>`).join('');
  } catch(e) { el.innerHTML = `<p style="color:var(--error);padding:20px">${e.message}</p>`; }
}

async function toggleBatchSamples(batchId) {
  const el = document.getElementById(`batch-samples-${batchId}`);
  if (!el) return;
  if (el.style.display !== 'none') { el.style.display = 'none'; return; }
  el.style.display = '';
  el.innerHTML = '<p style="color:var(--text-tertiary);font-size:13px">Loading samples…</p>';
  try {
    const data = await api.get(`/pro-lab/batches/${batchId}/samples`, { bust: true });
    const samples = data.samples || data || [];
    el.innerHTML = `
      <div style="margin-bottom:8px"><button class="btn btn-sm btn-outline" onclick="showAddSampleModal('${batchId}')">+ Add Sample</button></div>
      ${samples.length ? `<table style="width:100%;font-size:12px;border-collapse:collapse">
        <thead><tr><th style="text-align:left;padding:4px">Code</th><th style="text-align:left;padding:4px">Referral</th><th style="text-align:left;padding:4px">Collected</th></tr></thead>
        <tbody>${samples.map(s => `<tr><td style="padding:4px;font-variant-numeric:tabular-nums">${s.sample_code}</td><td style="padding:4px">${s.referral_id||'—'}</td><td style="padding:4px">${formatDate(s.collected_at)}</td></tr>`).join('')}</tbody>
      </table>` : '<p style="color:var(--text-tertiary);font-size:13px">No samples yet.</p>'}`;
  } catch(e) { el.innerHTML = `<p style="color:var(--error);font-size:13px">${e.message}</p>`; }
}

function showAddSampleModal(batchId) {
  _currentBatchId = batchId;
  document.getElementById('sample-referral').value = '';
  document.getElementById('sample-code').value = '';
  document.getElementById('sample-collected').value = '';
  document.getElementById('sample-modal').style.display = 'flex';
}
function hideSampleModal() { document.getElementById('sample-modal').style.display = 'none'; }

async function saveSample() {
  const payload = {
    batch_id: _currentBatchId,
    referral_id: document.getElementById('sample-referral').value.trim() || null,
    sample_code: document.getElementById('sample-code').value.trim(),
    collected_at: document.getElementById('sample-collected').value,
  };
  if (!payload.sample_code) { showToast('Sample code required', 'error'); return; }
  try {
    await api.post('/pro-lab/batches/samples', payload);
    showToast('Sample added');
    hideSampleModal();
    toggleBatchSamples(_currentBatchId);
  } catch(e) { showToast(e.message, 'error'); }
}

function showCreateBatchModal() {
  document.getElementById('batch-code-input').value = '';
  document.getElementById('create-batch-modal').style.display = 'flex';
}
function hideCreateBatchModal() { document.getElementById('create-batch-modal').style.display = 'none'; }

async function createBatch() {
  const batch_code = document.getElementById('batch-code-input').value.trim();
  if (!batch_code) { showToast('Batch code required', 'error'); return; }
  try {
    await api.post('/pro-lab/batches', { batch_code });
    showToast('Batch created');
    hideCreateBatchModal();
    loadBatches();
  } catch(e) { showToast(e.message, 'error'); }
}

async function completeBatch(batchId) {
  try { await api.put(`/pro-lab/batches/${batchId}`, { status: 'completed' }); showToast('Batch completed'); loadBatches(); }
  catch(e) { showToast(e.message, 'error'); }
}

// ── TAT Analytics ─────────────────────────────────────────────────────────────

async function loadTATAnalytics() {
  const el = document.getElementById('tat-analytics');
  if (!el) return;
  el.innerHTML = '<p style="color:var(--text-tertiary);padding:20px">Loading…</p>';
  try {
    const data = await api.get('/pro-lab/analytics/tat', { bust: true });
    const list = data.tests || data || [];
    if (!list.length) { el.innerHTML = '<p style="color:var(--text-tertiary);padding:20px">No TAT data.</p>'; return; }
    const max = Math.max(...list.map(t => parseFloat(t.avg_hours)||0), 1);
    el.innerHTML = `
      <div class="table-wrap" style="margin-bottom:20px"><table><thead><tr><th>Test Type</th><th>Avg Hours</th><th>Distribution</th></tr></thead>
        <tbody>${list.map(t => {
          const pct = ((parseFloat(t.avg_hours)||0) / max * 100).toFixed(1);
          return `<tr>
            <td style="font-weight:500">${t.test_type || t.test_name}</td>
            <td style="font-variant-numeric:tabular-nums">${(parseFloat(t.avg_hours)||0).toFixed(1)}h</td>
            <td style="min-width:120px"><div style="background:var(--border);border-radius:4px;height:8px"><div style="background:var(--primary);width:${pct}%;height:100%;border-radius:4px"></div></div></td>
          </tr>`;
        }).join('')}</tbody>
      </table></div>`;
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
      if (target === 'report-templates') loadReportTemplates();
      else if (target === 'lab-equipment') loadLabEquipment();
      else if (target === 'qc-records') loadQCRecords();
      else if (target === 'batches') loadBatches();
      else if (target === 'tat-analytics') loadTATAnalytics();
      else if (target === 'billing') initBilling();
    });
  });
});
