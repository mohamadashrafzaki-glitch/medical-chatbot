if (!api.isLoggedIn()) { window.location.href = '/login'; }
else { const _u = api.getUser(); if (!_u || _u.role !== 'lab') api.logout(); }

const SERVICES = [
  'Blood Tests', 'Urinalysis', 'Microbiology', 'Pathology / Histology',
  'Genetic Testing', 'Hormone Tests', 'Cardiac Markers', 'Diabetes Screening',
  'Allergy Testing', 'COVID-19 Testing', 'Drug Screening', 'Liver Function Tests',
  'Kidney Function Tests', 'Thyroid Panel', 'Lipid Panel', 'Imaging (X-Ray)',
  'Imaging (Ultrasound)', 'Imaging (MRI)', 'Imaging (CT Scan)', 'ECG / EKG'
];

let subscriptionTier = 'basic';
let ordersCache = {};
const _staffCache = new Map();

document.querySelectorAll('.sidebar nav a[data-tab]').forEach(a => {
  a.addEventListener('click', (e) => {
    e.preventDefault();
    document.querySelectorAll('.sidebar nav a').forEach(l => l.classList.remove('active'));
    a.classList.add('active');
    document.querySelectorAll('main > section').forEach(s => s.style.display = 'none');
    document.getElementById(`tab-${a.dataset.tab}`).style.display = 'block';
    if (a.dataset.tab === 'results') loadResults();
    if (a.dataset.tab === 'referrals') loadDoctorReferrals();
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
    loadOrders(t.dataset.status);
  });
});

async function loadInfo() {
  try {
    const info = await api.get('/lab/info');
    subscriptionTier = info.subscription_tier || 'basic';
    const navCrm = document.getElementById('nav-crm');
    if (navCrm) navCrm.style.display = subscriptionTier === 'premium' ? '' : 'none';
    const savedServices = Array.isArray(info.available_services) ? info.available_services : [];

    document.getElementById('lab-name').textContent = info.name || 'My Lab';
    document.getElementById('prof-name').value = info.name || '';
    document.getElementById('prof-email').value = info.email || '';
    document.getElementById('prof-phone').value = info.phone || '';
    document.getElementById('prof-address').value = info.address || '';
    initGeoSelects('prof-country', 'prof-city', info.country || '', info.city || '');
    document.getElementById('prof-desc').value = info.description || '';
    if (info.created_at) document.getElementById('prof-joined').textContent = formatDate(info.created_at);

    document.getElementById('services-list').innerHTML = SERVICES.map(svc =>
      `<label style="display:flex;align-items:center;gap:10px;cursor:pointer;font-size:14px">
        <input type="checkbox" value="${svc}" ${savedServices.includes(svc) ? 'checked' : ''} style="width:16px;height:16px;cursor:pointer">
        ${svc}
      </label>`).join('');

    renderCatalogSection();
  } catch (e) { console.error('Failed to load lab info', e); }
}

function renderCatalogSection() {
  const el = document.getElementById('catalog-content');
  if (subscriptionTier !== 'premium') {
    el.innerHTML = `<div class="card" style="padding:24px;text-align:center;color:var(--text-secondary)">
      <h3 style="color:var(--secondary)">🔒 Premium Feature</h3>
      <p style="margin:12px 0">Manage your test catalog, set prices, and control availability for each test.</p>
      <button class="btn btn-secondary">Upgrade to Premium — $49.99/mo</button>
    </div>`;
    return;
  }
  el.innerHTML = `
    <div style="display:flex;justify-content:flex-end;margin-bottom:16px">
      <button class="btn btn-primary btn-sm" onclick="showAddTestModal()">+ Add Test</button>
    </div>
    <div class="card"><div class="table-wrap"><table>
      <thead><tr><th>Test Name</th><th>Code</th><th>Description</th><th>Price</th><th>Turnaround</th><th>Available</th></tr></thead>
      <tbody id="catalog-tbody"></tbody>
    </table></div></div>`;
  loadTests();
}

async function loadTests() {
  try {
    const data = await api.get('/lab/tests');
    const tbody = document.getElementById('catalog-tbody');
    if (!tbody) return;
    tbody.innerHTML = data.length === 0
      ? '<tr><td colspan="6" style="text-align:center;padding:24px;color:var(--text-secondary)">No tests in catalog yet.</td></tr>'
      : data.map(t => `<tr>
          <td><strong>${htmlEscape(t.test_name)}</strong></td>
          <td>${htmlEscape(t.test_code) || '—'}</td>
          <td style="font-size:12px;color:var(--text-secondary)">${htmlEscape(t.description) || '—'}</td>
          <td>$${parseFloat(t.price || 0).toFixed(2)}</td>
          <td>${htmlEscape(t.turnaround_hours)}h</td>
          <td><span class="badge badge-${t.is_available ? 'success' : 'error'}">${t.is_available ? 'Yes' : 'No'}</span></td>
        </tr>`).join('');
  } catch (e) { console.error(e); }
}

function showAddTestModal() {
  const overlay = document.createElement('div');
  overlay.className = 'modal-overlay';
  overlay.innerHTML = `<div class="modal">
    <h3>Add Test to Catalog</h3>
    <label style="display:flex;flex-direction:column;gap:6px;font-size:14px;margin-bottom:12px">Test Name *<input id="test-name" class="input" placeholder="e.g. Complete Blood Count"></label>
    <label style="display:flex;flex-direction:column;gap:6px;font-size:14px;margin-bottom:12px">Test Code<input id="test-code" class="input" placeholder="e.g. CBC"></label>
    <label style="display:flex;flex-direction:column;gap:6px;font-size:14px;margin-bottom:12px">Description<input id="test-desc" class="input" placeholder="Optional"></label>
    <label style="display:flex;flex-direction:column;gap:6px;font-size:14px;margin-bottom:12px">Price ($)<input id="test-price" class="input" type="number" min="0" step="0.01" value="0"></label>
    <label style="display:flex;flex-direction:column;gap:6px;font-size:14px;margin-bottom:12px">Turnaround (hours)<input id="test-hours" class="input" type="number" min="1" value="24"></label>
    <div style="display:flex;gap:8px;margin-top:16px;justify-content:flex-end">
      <button class="btn btn-secondary" onclick="this.closest('.modal-overlay').remove()">Cancel</button>
      <button class="btn btn-primary" onclick="submitTest(this)">Add Test</button>
    </div>
  </div>`;
  document.body.appendChild(overlay);
}

async function submitTest(btn) {
  const testName = document.getElementById('test-name').value.trim();
  if (!testName) { showToast('Test name is required', 'error'); return; }
  btn.disabled = true;
  try {
    await api.post('/lab/tests', {
      testName,
      testCode: document.getElementById('test-code').value.trim() || undefined,
      description: document.getElementById('test-desc').value.trim() || undefined,
      price: parseFloat(document.getElementById('test-price').value) || 0,
      turnaroundHours: parseInt(document.getElementById('test-hours').value) || 24,
    });
    btn.closest('.modal-overlay').remove();
    showToast('Test added');
    loadTests();
  } catch (e) {
    showToast(e.message || 'Failed to add test', 'error');
    btn.disabled = false;
  }
}

function _orderSkeleton(cols) {
  return Array.from({ length: 5 }, () =>
    `<tr class="sk-row">${Array.from({ length: cols }, () => '<td><span class="sk sk-text" style="width:80px"></span></td>').join('')}</tr>`
  ).join('');
}

async function loadOrders(status = '') {
  document.getElementById('orders-tbody').innerHTML = _orderSkeleton(6);
  try {
    const q = status ? `?status=${status}` : '';
    const data = await api.get(`/lab/orders${q}`);

    document.getElementById('stat-pending').textContent = data.filter(o => o.status === 'pending').length;
    document.getElementById('stat-processing').textContent = data.filter(o => ['sample_collected', 'processing'].includes(o.status)).length;
    document.getElementById('stat-ready').textContent = data.filter(o => o.status === 'results_ready').length;

    ordersCache = {};
    data.forEach(o => { ordersCache[o.id] = o.items || []; });

    document.getElementById('orders-tbody').innerHTML = data.length === 0
      ? '<tr><td colspan="6" style="text-align:center;padding:24px;color:var(--text-secondary)">No orders found.</td></tr>'
      : data.map(o => {
          const tests = (o.items || []).map(i => i.test_name).filter(Boolean).join(', ') || '—';
          const doctor = o.doctor_first ? `Dr. ${o.doctor_first} ${o.doctor_last || ''}` : 'Walk-in';
          const actions = [];
          const idAttr = htmlEscape(String(o.id));
          if (o.status === 'pending') {
            actions.push(`<button class="btn btn-sm btn-primary" data-action="advance" data-order-id="${idAttr}" data-status="sample_collected">Collect Samples</button>`);
            actions.push(`<button class="btn btn-sm btn-outline" data-action="advance" data-order-id="${idAttr}" data-status="cancelled">Cancel</button>`);
          }
          if (o.status === 'sample_collected') {
            actions.push(`<button class="btn btn-sm btn-primary" data-action="advance" data-order-id="${idAttr}" data-status="processing">Start Processing</button>`);
          }
          if (o.status === 'processing') {
            actions.push(`<button class="btn btn-sm btn-primary" data-action="upload-results" data-order-id="${idAttr}">Upload Results</button>`);
          }
          return `<tr>
            <td><strong>${htmlEscape(o.order_number)}</strong><br><span style="font-size:11px;color:var(--text-secondary)">${htmlEscape((o.source || '').replace(/_/g,' '))}</span></td>
            <td>${htmlEscape(o.patient_first) || ''} ${htmlEscape(o.patient_last) || ''}</td>
            <td style="font-size:12px">${htmlEscape(doctor)}</td>
            <td style="font-size:12px;max-width:180px">${htmlEscape(tests)}</td>
            <td><span class="badge badge-${o.status === 'pending' ? 'warning' : ['results_ready','delivered'].includes(o.status) ? 'success' : 'info'}">${htmlEscape(o.status.replace(/_/g,' '))}</span></td>
            <td><div style="display:flex;gap:6px;flex-wrap:wrap;align-items:center">${actions.join('')}</div></td>
          </tr>`;
        }).join('');
  } catch (e) { console.error(e); }
}

// Delegated click — order rows are re-rendered on every loadOrders(), so one
// listener on the static tbody replaces per-row inline onclick handlers.
document.getElementById('orders-tbody')?.addEventListener('click', (e) => {
  const btn = e.target.closest('button[data-action][data-order-id]');
  if (!btn) return;
  if (btn.dataset.action === 'advance') advanceOrder(btn.dataset.orderId, btn.dataset.status);
  else if (btn.dataset.action === 'upload-results') showUploadResultsModal(btn.dataset.orderId);
});

async function advanceOrder(id, status) {
  try {
    await api.put(`/lab/orders/${id}/status`, { status });
    showToast(`Order: ${status.replace(/_/g,' ')}`);
    loadOrders();
  } catch (e) { showToast(e.message || 'Failed to update order', 'error'); }
}

// Results modal mode: 'manual' (per-item rows) or 'pdf' (uploaded result file).
let _resultsMode = 'manual';
let _resultsPdfFile = null;

function showUploadResultsModal(orderId) {
  document.getElementById('modal-order-id').value = orderId;
  document.getElementById('res-date').value = new Date().toISOString().split('T')[0];
  document.getElementById('res-notes').value = '';

  const tbody = document.getElementById('result-rows');
  tbody.innerHTML = '';
  const items = ordersCache[orderId] || [];
  const rows = items.length > 0 ? items : [{ test_name: '' }];
  rows.forEach(item => addResultRow(item.test_name || ''));

  // Reset to manual mode + clear any prior PDF selection.
  _resultsPdfFile = null;
  setResultsMode('manual');
  const dropLabel = document.getElementById('res-drop-label');
  if (dropLabel) dropLabel.textContent = 'Drop file here or browse';
  const dz = document.getElementById('res-drop-zone');
  if (dz) { dz.style.borderColor = 'var(--border)'; dz.style.background = ''; }

  document.getElementById('results-modal').classList.add('show');
}

function addResultRow(testName = '') {
  const tr = document.createElement('tr');
  const escaped = htmlEscape(testName);
  tr.innerHTML = `
    <td><input class="input" style="padding:4px 8px;font-size:12px;min-width:120px" placeholder="Test name" value="${escaped}"></td>
    <td><input class="input" style="padding:4px 8px;font-size:12px;width:70px" placeholder="Value"></td>
    <td><select class="input unit-select" style="padding:4px 8px;font-size:12px;width:75px" onchange="toggleUnitOther(this)">
      <option value="">—</option>
      <option value="g/L">g/L</option>
      <option value="mg/dL">mg/dL</option>
      <option value="mmol/L">mmol/L</option>
      <option value="μmol/L">μmol/L</option>
      <option value="IU/L">IU/L</option>
      <option value="U/L">U/L</option>
      <option value="mEq/L">mEq/L</option>
      <option value="%">%</option>
      <option value="x10³/μL">x10³/μL</option>
      <option value="x10⁶/μL">x10⁶/μL</option>
      <option value="sec">sec</option>
      <option value="pg">pg</option>
      <option value="fL">fL</option>
      <option value="ng/mL">ng/mL</option>
      <option value="mIU/mL">mIU/mL</option>
      <option value="other">other</option>
    </select><input class="input unit-other" type="text" maxlength="50" placeholder="unit" style="display:none;margin-top:4px;padding:4px 8px;font-size:12px;width:75px"></td>
    <td><input class="input" style="padding:4px 8px;font-size:12px;width:90px" placeholder="4.0–5.5"></td>
    <td><select class="input" style="padding:4px 8px;font-size:12px;width:80px">
      <option value="normal">Normal</option>
      <option value="high">High</option>
      <option value="low">Low</option>
      <option value="critical">Critical</option>
    </select></td>
    <td><button style="background:none;border:none;cursor:pointer;color:var(--error);font-size:18px;line-height:1;padding:2px 6px" onclick="this.closest('tr').remove()">×</button></td>`;
  document.getElementById('result-rows').appendChild(tr);
}

function setResultsMode(mode) {
  _resultsMode = mode;
  const manual = mode === 'manual';
  const manualPane = document.getElementById('res-manual-pane');
  const pdfPane = document.getElementById('res-pdf-pane');
  if (manualPane) manualPane.style.display = manual ? 'block' : 'none';
  if (pdfPane) pdfPane.style.display = manual ? 'none' : 'block';
  document.getElementById('res-mode-manual').className = `btn btn-sm ${manual ? 'btn-primary' : 'btn-outline'}`;
  document.getElementById('res-mode-pdf').className = `btn btn-sm ${manual ? 'btn-outline' : 'btn-primary'}`;
}

function handleResFileDrop(e) {
  e.preventDefault();
  document.getElementById('res-drop-zone').style.borderColor = 'var(--primary)';
  document.getElementById('res-drop-zone').style.background = 'rgba(0,201,167,.04)';
  const file = e.dataTransfer.files[0];
  if (file) { _resultsPdfFile = file; document.getElementById('res-drop-label').textContent = file.name; }
}

function handleResFileSelect(input) {
  const file = input.files[0];
  if (file) {
    _resultsPdfFile = file;
    document.getElementById('res-drop-label').textContent = file.name;
    document.getElementById('res-drop-zone').style.borderColor = 'var(--primary)';
    document.getElementById('res-drop-zone').style.background = 'rgba(0,201,167,.04)';
  }
}

// Reveal a free-text input when the unit "other" option is chosen.
function toggleUnitOther(sel) {
  const txt = sel.parentElement.querySelector('.unit-other');
  if (!txt) return;
  if (sel.value === 'other') {
    txt.style.display = 'block';
    txt.focus();
  } else {
    txt.style.display = 'none';
    txt.value = '';
  }
}

// Returns the typed custom unit when "other" is selected, else the select value.
function resolveUnit(unitSelect) {
  if (!unitSelect) return '';
  if (unitSelect.value === 'other') {
    const txt = unitSelect.parentElement.querySelector('.unit-other');
    return (txt && txt.value.trim()) || '';
  }
  return unitSelect.value.trim();
}

function hideResultsModal() {
  document.getElementById('results-modal').classList.remove('show');
}

async function submitResults() {
  const orderId = document.getElementById('modal-order-id').value;
  const resultDate = document.getElementById('res-date').value;
  const notes = document.getElementById('res-notes').value.trim();
  // The mode-toggle buttons also carry .btn-primary, so target the submit button by its handler.
  const btn = document.querySelector('#results-modal button[onclick="submitResults()"]');

  // PDF mode — upload via the same /api/upload transport the referral upload uses,
  // then attach the returned file URL to the order results.
  if (_resultsMode === 'pdf') {
    if (!_resultsPdfFile) { showToast('Select a result file first', 'error'); return; }
    btn.disabled = true;
    try {
      const fd = new FormData();
      fd.append('file', _resultsPdfFile);
      const doUpload = async () => {
        const ctrl = new AbortController();
        const tid = setTimeout(() => ctrl.abort(), 12000);
        try {
          return await fetch('/api/upload', { method: 'POST', headers: { Authorization: `Bearer ${api.getToken()}` }, body: fd, signal: ctrl.signal });
        } finally { clearTimeout(tid); }
      };
      let uploadRes = await doUpload();
      // Raw fetch bypasses ApiClient's 401 auto-refresh — retry once after refresh.
      if (uploadRes.status === 401 && await api.ensureFreshToken()) uploadRes = await doUpload();
      if (!uploadRes.ok) { showToast('File upload failed — try again', 'error'); return; }
      const uploadData = await uploadRes.json();
      const fileUrl = uploadData.url || uploadData.key || '';
      await api.post(`/lab/orders/${orderId}/results`, { resultDate, notes, fileUrl, items: [] });
      hideResultsModal();
      showToast('Results uploaded — go to Results tab to release to patient');
      loadOrders();
    } catch (e) {
      showToast(e.message || 'Failed to upload results', 'error');
    } finally { btn.disabled = false; }
    return;
  }

  // Manual per-item entry. Column selectors (td:nth-child) stay correct despite
  // the extra hidden "other" unit input added to the unit cell.
  const allRows = Array.from(document.querySelectorAll('#result-rows tr')).map(tr => {
    const inputs = tr.querySelectorAll('input, select');
    const refRange = tr.querySelector('td:nth-child(4) input');
    const flagSelect = tr.querySelector('td:nth-child(5) select');
    return {
      testName: inputs[0].value.trim(),
      value: inputs[1].value.trim(),
      unit: resolveUnit(tr.querySelector('.unit-select')),
      referenceRange: refRange ? refRange.value.trim() : '',
      flag: flagSelect ? flagSelect.value : 'normal',
    };
  });

  const incomplete = allRows.filter(i => i.testName && !i.value);
  if (incomplete.length > 0) {
    showToast(`Fill value for: ${incomplete.map(i => i.testName).join(', ')}`, 'error');
    return;
  }
  const items = allRows.filter(i => i.testName && i.value);
  if (items.length === 0) { showToast('Add at least one result row with a test name and value', 'error'); return; }

  btn.disabled = true;
  try {
    await api.post(`/lab/orders/${orderId}/results`, { resultDate, notes, items });
    hideResultsModal();
    showToast('Results uploaded — go to Results tab to release to patient');
    loadOrders();
  } catch (e) {
    showToast(e.message || 'Failed to upload results', 'error');
  } finally { btn.disabled = false; }
}

async function loadResults() {
  try {
    const data = await api.get('/lab/results');
    document.getElementById('results-tbody').innerHTML = data.length === 0
      ? '<tr><td colspan="6" style="text-align:center;padding:24px;color:var(--text-secondary)">No results issued yet.</td></tr>'
      : data.map(r => {
          const tests = (r.items || []).filter(Boolean).map(i => i.test_name).join(', ') || '—';
          const releasedDate = r.released_at ? new Date(r.released_at).toLocaleDateString() : '';
          return `<tr>
            <td><strong>${htmlEscape(r.order_number)}</strong></td>
            <td>${htmlEscape(r.first_name) || ''} ${htmlEscape(r.last_name) || ''}</td>
            <td>${new Date(r.result_date || r.created_at).toLocaleDateString()}</td>
            <td style="font-size:12px;max-width:200px">${htmlEscape(tests)}</td>
            <td><span class="badge badge-${r.is_released ? 'success' : 'warning'}">${r.is_released ? 'Released' : 'Pending'}</span></td>
            <td>${!r.is_released
              ? `<button class="btn btn-sm btn-primary" data-action="release" data-result-id="${htmlEscape(String(r.id))}">Release to Patient</button>`
              : `<span style="font-size:11px;color:var(--text-secondary)">${releasedDate}</span>`}
            </td>
          </tr>`;
        }).join('');
  } catch (e) { console.error(e); }
}

// Delegated click — result rows are re-rendered on every loadResults(), so one
// listener on the static tbody replaces per-row inline onclick handlers.
document.getElementById('results-tbody')?.addEventListener('click', (e) => {
  const btn = e.target.closest('button[data-action="release"][data-result-id]');
  if (btn) releaseResult(btn.dataset.resultId);
});

async function releaseResult(id) {
  try {
    await api.put(`/lab/results/${id}/release`);
    showToast('Results released to patient');
    loadResults();
  } catch (e) { showToast(e.message || 'Failed to release', 'error'); }
}

async function saveProfile() {
  const btn = document.getElementById('prof-save-btn');
  btn.disabled = true;
  try {
    await api.put('/lab/info', {
      name: document.getElementById('prof-name').value.trim(),
      phone: document.getElementById('prof-phone').value.trim(),
      address: document.getElementById('prof-address').value.trim(),
      city: document.getElementById('prof-city').value.trim(),
      country: document.getElementById('prof-country').value.trim(),
      description: document.getElementById('prof-desc').value.trim(),
    });
    document.getElementById('lab-name').textContent = document.getElementById('prof-name').value.trim();
    showToast('Profile saved');
  } catch (e) { showToast(e.message || 'Failed to save', 'error'); }
  finally { btn.disabled = false; }
}

async function saveServices() {
  const checked = Array.from(
    document.querySelectorAll('#services-list input[type="checkbox"]:checked')
  ).map(cb => cb.value);
  try {
    await api.put('/lab/info', { availableServices: checked });
    showToast('Services saved');
  } catch (e) { showToast(e.message || 'Failed to save', 'error'); }
}

// ── Doctor Referrals ─────────────────────────────────────────────────────

const _refMap = new Map();
let _refUploadFile = null;

async function loadDoctorReferrals() {
  const tbody = document.getElementById('referrals-pending-tbody');
  tbody.innerHTML = '<tr><td colspan="8" style="text-align:center;padding:24px;color:var(--text-secondary)">Loading…</td></tr>';
  try {
    const data = await api.get('/lab/doctor-referrals');
    // A referral no longer needs an upload once results exist or the order is terminal.
    const DONE_STATUSES = ['uploaded', 'results_ready', 'delivered', 'completed', 'cancelled'];
    const pending = data.filter(r => !DONE_STATUSES.includes(r.status));
    const uploaded = data.filter(r => DONE_STATUSES.includes(r.status));
    document.getElementById('ref-stat-pending').textContent = pending.length;
    document.getElementById('ref-stat-uploaded').textContent = uploaded.length;
    tbody.innerHTML = data.length === 0
      ? '<tr><td colspan="8" style="text-align:center;padding:32px;color:var(--text-secondary)">No doctor referrals yet.</td></tr>'
      : data.map(r => {
          _refMap.set(String(r.id), r);
          const isPending = !DONE_STATUSES.includes(r.status);
          const bCls = isPending ? 'badge-warning' : 'badge-success';
          const tests = Array.isArray(r.tests) ? r.tests.join(', ') : (r.tests || '—');
          const docName = `Dr. ${r.doctor_first || ''} ${r.doctor_last || ''}`.trim();
          return `<tr>
            <td><strong>#${htmlEscape((r.order_number || r.id || '').toString().slice(-6).toUpperCase())}</strong></td>
            <td>${htmlEscape(r.patient_first) || ''} ${htmlEscape(r.patient_last) || ''}</td>
            <td>${htmlEscape(docName)}</td>
            <td><span style="font-size:11px;font-weight:600;text-transform:uppercase;color:var(--primary)">${htmlEscape(r.type) || 'lab'}</span></td>
            <td style="font-size:12px;max-width:160px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis" title="${htmlEscape(tests)}">${htmlEscape(tests)}</td>
            <td style="font-size:12px;color:var(--text-secondary)">${r.created_at ? formatDate(r.created_at) : '—'}</td>
            <td><span class="badge ${bCls}">${htmlEscape(r.status) || 'pending'}</span></td>
            <td>${isPending
              ? `<button class="btn btn-sm btn-primary" data-action="upload-referral" data-referral-id="${htmlEscape(String(r.id))}">Upload</button>`
              : `<span style="font-size:12px;color:var(--text-secondary)">Done</span>`
            }</td>
          </tr>`;
        }).join('');
  } catch (e) {
    tbody.innerHTML = `<tr><td colspan="8" style="text-align:center;padding:24px;color:var(--text-secondary)">Failed to load referrals.</td></tr>`;
  }
}

// Delegated click — referral rows are re-rendered on every loadDoctorReferrals(),
// so one listener on the static tbody replaces per-row inline onclick handlers.
document.getElementById('referrals-pending-tbody')?.addEventListener('click', (e) => {
  const btn = e.target.closest('button[data-action="upload-referral"][data-referral-id]');
  if (btn) openReferralUploadById(btn.dataset.referralId);
});

function openReferralUploadById(id) {
  const r = _refMap.get(String(id));
  if (!r) return;
  const patientName = `${r.patient_first || ''} ${r.patient_last || ''}`.trim();
  const tests = Array.isArray(r.tests) ? r.tests.join(', ') : (r.tests || '—');
  openReferralUpload(r.id, patientName, tests);
}

function openReferralUpload(refId, patientName, tests) {
  _refUploadFile = null;
  document.getElementById('ref-upload-id').value = refId;
  document.getElementById('ref-upload-label').textContent = `Patient: ${patientName.trim()} — ${tests}`;
  document.getElementById('ref-upload-notes').value = '';
  document.getElementById('ref-drop-label').textContent = 'Drop file here or browse';
  document.getElementById('ref-drop-zone').style.borderColor = 'var(--border)';
  document.getElementById('ref-drop-zone').style.background = '';
  document.getElementById('ref-upload-modal').classList.add('show');
}

function hideReferralUpload() {
  document.getElementById('ref-upload-modal').classList.remove('show');
  _refUploadFile = null;
}

function handleRefFileDrop(e) {
  e.preventDefault();
  document.getElementById('ref-drop-zone').style.borderColor = 'var(--primary)';
  document.getElementById('ref-drop-zone').style.background = 'rgba(0,201,167,.04)';
  const file = e.dataTransfer.files[0];
  if (file) { _refUploadFile = file; document.getElementById('ref-drop-label').textContent = file.name; }
}

function handleRefFileSelect(input) {
  const file = input.files[0];
  if (file) {
    _refUploadFile = file;
    document.getElementById('ref-drop-label').textContent = file.name;
    document.getElementById('ref-drop-zone').style.borderColor = 'var(--primary)';
    document.getElementById('ref-drop-zone').style.background = 'rgba(0,201,167,.04)';
  }
}

async function submitReferralUpload() {
  const refId = document.getElementById('ref-upload-id').value;
  const notes = document.getElementById('ref-upload-notes').value.trim();
  const btn = document.getElementById('ref-upload-btn');
  let results_payload_url = '';

  if (!_refUploadFile) { showToast('Select a result file first', 'error'); return; }

  btn.disabled = true; btn.textContent = 'Uploading…';
  try {
    const fd = new FormData();
    fd.append('file', _refUploadFile);
    // Multipart upload — must use raw fetch; ApiClient only handles JSON.
    const doUpload = async () => {
      const ctrl = new AbortController();
      const tid = setTimeout(() => ctrl.abort(), 12000);
      try {
        return await fetch('/api/upload', { method: 'POST', headers: { Authorization: `Bearer ${api.getToken()}` }, body: fd, signal: ctrl.signal });
      } finally { clearTimeout(tid); }
    };
    let uploadRes = await doUpload();
    // Raw fetch bypasses ApiClient's 401 auto-refresh — retry once after refresh
    if (uploadRes.status === 401 && await api.ensureFreshToken()) uploadRes = await doUpload();
    if (uploadRes.ok) {
      const uploadData = await uploadRes.json();
      results_payload_url = uploadData.url || uploadData.key || '';
    } else {
      results_payload_url = `pending:${_refUploadFile.name}`;
    }

    await api.put(`/appointments/referrals/${refId}/upload`, { resultsPayloadUrl: results_payload_url, notes });
    hideReferralUpload();
    showToast('Result uploaded — patient notified');
    loadDoctorReferrals();
  } catch (e) {
    showToast(e.message || 'Upload failed', 'error');
  } finally { btn.disabled = false; btn.textContent = 'Upload Result'; }
}

loadInfo();
loadOrders();

(function initLiveUpdates() {
  if (typeof io === 'undefined') return;
  const token = localStorage.getItem('access_token');
  if (!token) return;
  const socket = io({ auth: { token }, reconnectionAttempts: 5 });
  socket.on('new_lab_order', () => { loadOrders(); loadDoctorReferrals(); });
  socket.on('connect_error', () => {});
})();

// Expose functions needed by inline HTML handlers
window.loadDoctorReferrals = loadDoctorReferrals;
window.handleRefFileDrop = handleRefFileDrop;
window.handleRefFileSelect = handleRefFileSelect;
window.hideReferralUpload = hideReferralUpload;
window.submitReferralUpload = submitReferralUpload;
window.addResultRow = addResultRow;
window.hideResultsModal = hideResultsModal;
window.submitResults = submitResults;
window.setResultsMode = setResultsMode;
window.handleResFileDrop = handleResFileDrop;
window.handleResFileSelect = handleResFileSelect;
window.toggleUnitOther = toggleUnitOther;
window.advanceOrder = advanceOrder;
window.showUploadResultsModal = showUploadResultsModal;
window.releaseResult = releaseResult;
window.showAddTestModal = showAddTestModal;
window.submitTest = submitTest;
window.openReferralUpload = openReferralUpload;
window.saveProfile = saveProfile;
window.saveServices = saveServices;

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
