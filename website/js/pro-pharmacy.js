// pro-pharmacy.js — Pro feature tabs for the Pharmacy dashboard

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

// ── Suppliers ─────────────────────────────────────────────────────────────────

async function loadSuppliers() {
  const tbody = document.getElementById('suppliers-tbody');
  if (!tbody) return;
  tbody.innerHTML = '<tr><td colspan="5" style="text-align:center;padding:20px;color:var(--text-tertiary)">Loading…</td></tr>';
  try {
    const data = await api.get('/pro-pharmacy/suppliers', { bust: true });
    const list = data.suppliers || data || [];
    if (!list.length) { tbody.innerHTML = '<tr><td colspan="5" style="text-align:center;padding:20px;color:var(--text-tertiary)">No suppliers.</td></tr>'; return; }
    tbody.innerHTML = list.map(s => `
      <tr>
        <td style="font-weight:500">${s.name}</td>
        <td>${s.contact_email || '—'}</td>
        <td>${s.contact_phone || '—'}</td>
        <td><span style="background:${s.is_active ? '#d1fae5' : '#f3f4f6'};color:${s.is_active ? '#065f46' : '#374151'};font-size:11px;padding:2px 8px;border-radius:4px;font-weight:600">${s.is_active ? 'Active' : 'Inactive'}</span></td>
        <td>
          <button class="btn btn-sm btn-outline" onclick="showSupplierModal(${JSON.stringify(s).replace(/"/g,'&quot;')})">Edit</button>
          <button class="btn btn-sm btn-outline" style="margin-left:6px" onclick="toggleSupplier('${s.id}',${!s.is_active})">${s.is_active ? 'Deactivate' : 'Activate'}</button>
        </td>
      </tr>`).join('');
  } catch(e) { tbody.innerHTML = `<tr><td colspan="5" style="text-align:center;padding:20px;color:var(--error)">${e.message}</td></tr>`; }
}

function showSupplierModal(s) {
  document.getElementById('sup-id').value = s?.id || '';
  document.getElementById('sup-name').value = s?.name || '';
  document.getElementById('sup-email').value = s?.contact_email || '';
  document.getElementById('sup-phone').value = s?.contact_phone || '';
  document.getElementById('supplier-modal').style.display = 'flex';
}
function hideSupplierModal() { document.getElementById('supplier-modal').style.display = 'none'; }

async function saveSupplier() {
  const id = document.getElementById('sup-id').value;
  const payload = {
    name: document.getElementById('sup-name').value.trim(),
    contact_email: document.getElementById('sup-email').value.trim(),
    contact_phone: document.getElementById('sup-phone').value.trim(),
  };
  if (!payload.name) { showToast('Name required', 'error'); return; }
  try {
    if (id) { await api.put(`/pro-pharmacy/suppliers/${id}`, payload); }
    else { await api.post('/pro-pharmacy/suppliers', payload); }
    showToast('Supplier saved');
    hideSupplierModal();
    loadSuppliers();
  } catch(e) { showToast(e.message, 'error'); }
}

async function toggleSupplier(id, isActive) {
  try { await api.put(`/pro-pharmacy/suppliers/${id}`, { is_active: isActive }); showToast('Updated'); loadSuppliers(); }
  catch(e) { showToast(e.message, 'error'); }
}

// ── Purchase Orders ───────────────────────────────────────────────────────────

function poStatusBadge(status) {
  const map = { pending: ['#fef3c7','#92400e'], received: ['#d1fae5','#065f46'], cancelled: ['#f3f4f6','#374151'] };
  const [bg, color] = map[status] || ['#f3f4f6','#374151'];
  return `<span style="background:${bg};color:${color};font-size:11px;padding:2px 8px;border-radius:4px;font-weight:600">${status}</span>`;
}

async function loadPurchaseOrders() {
  const tbody = document.getElementById('po-tbody');
  if (!tbody) return;
  tbody.innerHTML = '<tr><td colspan="5" style="text-align:center;padding:20px;color:var(--text-tertiary)">Loading…</td></tr>';
  try {
    const data = await api.get('/pro-pharmacy/purchase-orders', { bust: true });
    const list = data.orders || data || [];
    if (!list.length) { tbody.innerHTML = '<tr><td colspan="5" style="text-align:center;padding:20px;color:var(--text-tertiary)">No purchase orders.</td></tr>'; return; }
    tbody.innerHTML = list.map(po => `
      <tr>
        <td style="font-weight:500;font-variant-numeric:tabular-nums">${po.reference_number || po.id}</td>
        <td>${po.supplier_name || po.supplier_id || '—'}</td>
        <td>${poStatusBadge(po.status)}</td>
        <td style="font-variant-numeric:tabular-nums">$${(parseFloat(po.total_amount)||0).toFixed(2)}</td>
        <td>${po.status === 'pending' ? `<button class="btn btn-sm btn-outline" onclick="markPOReceived('${po.id}')">Mark Received</button>` : ''}</td>
      </tr>`).join('');
  } catch(e) { tbody.innerHTML = `<tr><td colspan="5" style="text-align:center;padding:20px;color:var(--error)">${e.message}</td></tr>`; }
}

async function markPOReceived(id) {
  try { await api.put(`/pro-pharmacy/purchase-orders/${id}`, { status: 'received' }); showToast('Marked received'); loadPurchaseOrders(); }
  catch(e) { showToast(e.message, 'error'); }
}

function showPOModal() {
  document.getElementById('po-supplier-id').value = '';
  document.getElementById('po-items-body').innerHTML = '';
  addPOItem();
  document.getElementById('po-modal').style.display = 'flex';
}
function hidePOModal() { document.getElementById('po-modal').style.display = 'none'; }

function addPOItem() {
  const tbody = document.getElementById('po-items-body');
  const row = document.createElement('tr');
  row.innerHTML = `
    <td><input class="input" style="width:100%;min-width:120px" type="text" placeholder="Medication"></td>
    <td><input class="input" style="width:70px;font-variant-numeric:tabular-nums" type="number" min="1" value="1"></td>
    <td><input class="input" style="width:90px;font-variant-numeric:tabular-nums" type="number" min="0" step="0.01" placeholder="0.00"></td>
    <td><button type="button" style="background:none;border:none;cursor:pointer;color:var(--error)" onclick="this.closest('tr').remove()">✕</button></td>`;
  tbody.appendChild(row);
}

async function savePO() {
  const supplier_id = document.getElementById('po-supplier-id').value.trim();
  if (!supplier_id) { showToast('Supplier ID required', 'error'); return; }
  const items = [];
  document.querySelectorAll('#po-items-body tr').forEach(row => {
    const inputs = row.querySelectorAll('input');
    items.push({ medication_name: inputs[0].value, quantity: parseFloat(inputs[1].value)||1, unit_price: parseFloat(inputs[2].value)||0 });
  });
  const total_amount = items.reduce((sum, i) => sum + (i.quantity * i.unit_price), 0);
  try {
    await api.post('/pro-pharmacy/purchase-orders', { supplier_id, items, total_amount });
    showToast('Purchase order created');
    hidePOModal();
    loadPurchaseOrders();
  } catch(e) { showToast(e.message, 'error'); }
}

// ── Batch Lots ────────────────────────────────────────────────────────────────

async function loadBatchLots() {
  const tbody = document.getElementById('batch-tbody');
  if (!tbody) return;
  tbody.innerHTML = '<tr><td colspan="5" style="text-align:center;padding:20px;color:var(--text-tertiary)">Loading…</td></tr>';
  try {
    const data = await api.get('/pro-pharmacy/batch-lots', { bust: true });
    const list = data.lots || data || [];
    const soon = new Date(); soon.setDate(soon.getDate() + 30);
    if (!list.length) { tbody.innerHTML = '<tr><td colspan="5" style="text-align:center;padding:20px;color:var(--text-tertiary)">No batch lots.</td></tr>'; return; }
    tbody.innerHTML = list.map(l => {
      const expiry = l.expiry_date ? new Date(l.expiry_date) : null;
      const expirySoon = expiry && expiry < soon;
      return `<tr>
        <td style="font-weight:500">${l.medication_name}</td>
        <td style="font-variant-numeric:tabular-nums">${l.lot_number || '—'}</td>
        <td style="${expirySoon ? 'color:var(--error);font-weight:600' : ''}">${formatDate(l.expiry_date)}${expirySoon ? ' ⚠' : ''}</td>
        <td style="font-variant-numeric:tabular-nums">${l.quantity}</td>
        <td><button class="btn btn-sm btn-outline" onclick="deleteBatchLot('${l.id}')">Remove</button></td>
      </tr>`;
    }).join('');
  } catch(e) { tbody.innerHTML = `<tr><td colspan="5" style="text-align:center;padding:20px;color:var(--error)">${e.message}</td></tr>`; }
}

function showBatchModal() {
  ['batch-med','batch-lot','batch-expiry','batch-qty'].forEach(id => { const el = document.getElementById(id); if(el) el.value=''; });
  document.getElementById('batch-modal').style.display = 'flex';
}
function hideBatchModal() { document.getElementById('batch-modal').style.display = 'none'; }

async function saveBatchLot() {
  const payload = {
    medication_name: document.getElementById('batch-med').value.trim(),
    lot_number: document.getElementById('batch-lot').value.trim(),
    expiry_date: document.getElementById('batch-expiry').value,
    quantity: parseInt(document.getElementById('batch-qty').value) || 0,
  };
  if (!payload.medication_name || !payload.quantity) { showToast('Medication and quantity required', 'error'); return; }
  try {
    await api.post('/pro-pharmacy/batch-lots', payload);
    showToast('Batch lot added');
    hideBatchModal();
    loadBatchLots();
  } catch(e) { showToast(e.message, 'error'); }
}

async function deleteBatchLot(id) {
  if (!confirm('Remove this batch lot?')) return;
  try { await api.del(`/pro-pharmacy/batch-lots/${id}`); showToast('Removed'); loadBatchLots(); }
  catch(e) { showToast(e.message, 'error'); }
}

// ── Reorder Alerts ────────────────────────────────────────────────────────────

async function loadReorderAlerts() {
  const tbody = document.getElementById('reorder-tbody');
  if (!tbody) return;
  tbody.innerHTML = '<tr><td colspan="4" style="text-align:center;padding:20px;color:var(--text-tertiary)">Loading…</td></tr>';
  try {
    const data = await api.get('/pro-pharmacy/reorder-alerts', { bust: true });
    const list = data.alerts || data || [];
    if (!list.length) { tbody.innerHTML = '<tr><td colspan="4" style="text-align:center;padding:20px;color:var(--text-tertiary)">No reorder alerts.</td></tr>'; return; }
    tbody.innerHTML = list.map(a => `
      <tr>
        <td style="font-weight:500">${a.medication_name}</td>
        <td style="font-variant-numeric:tabular-nums">${a.threshold_quantity}</td>
        <td>${a.last_alerted_at ? formatDate(a.last_alerted_at) : '—'}</td>
        <td>
          <label style="display:flex;align-items:center;gap:6px;cursor:pointer">
            <input type="checkbox" ${a.is_active ? 'checked' : ''} onchange="toggleReorderAlert('${a.id}', this.checked)">
            <span style="font-size:12px">${a.is_active ? 'Active' : 'Inactive'}</span>
          </label>
        </td>
      </tr>`).join('');
  } catch(e) { tbody.innerHTML = `<tr><td colspan="4" style="text-align:center;padding:20px;color:var(--error)">${e.message}</td></tr>`; }
}

async function toggleReorderAlert(id, isActive) {
  try { await api.put(`/pro-pharmacy/reorder-alerts/${id}`, { is_active: isActive }); showToast('Updated'); }
  catch(e) { showToast(e.message, 'error'); loadReorderAlerts(); }
}

// ── Inventory Analytics ───────────────────────────────────────────────────────

async function loadInventoryAnalytics() {
  const el = document.getElementById('inv-analytics');
  if (!el) return;
  el.innerHTML = '<p style="color:var(--text-tertiary);padding:20px">Loading…</p>';
  try {
    const data = await api.get('/pro-pharmacy/analytics/inventory', { bust: true });
    const movers = data.top_movers || [];
    el.innerHTML = `
      <div class="stats-grid" style="margin-bottom:20px">
        <div class="stat-card"><div><div class="value" style="font-variant-numeric:tabular-nums">${(parseFloat(data.turnover_rate_90d)||0).toFixed(2)}x</div><div class="label">Turnover (90d)</div></div></div>
        <div class="stat-card"><div><div class="value" style="font-variant-numeric:tabular-nums">${data.dead_stock_count||0}</div><div class="label">Dead Stock Items</div></div></div>
        <div class="stat-card"><div><div class="value" style="font-variant-numeric:tabular-nums">${(parseFloat(data.avg_margin_pct)||0).toFixed(1)}%</div><div class="label">Avg Margin</div></div></div>
      </div>
      <h4 style="margin:0 0 12px">Top Movers</h4>
      <div class="table-wrap"><table><thead><tr><th>Medication</th><th>Units Sold</th><th>Revenue</th></tr></thead>
        <tbody>${movers.map(m => `<tr>
          <td>${m.name}</td>
          <td style="font-variant-numeric:tabular-nums">${m.units_sold||0}</td>
          <td style="font-variant-numeric:tabular-nums">$${(parseFloat(m.revenue)||0).toFixed(2)}</td>
        </tr>`).join('')}</tbody>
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
      if (target === 'suppliers') loadSuppliers();
      else if (target === 'purchase-orders') loadPurchaseOrders();
      else if (target === 'batch-lots') loadBatchLots();
      else if (target === 'reorder-alerts') loadReorderAlerts();
      else if (target === 'inv-analytics') loadInventoryAnalytics();
      else if (target === 'billing') initBilling();
    });
  });
});
