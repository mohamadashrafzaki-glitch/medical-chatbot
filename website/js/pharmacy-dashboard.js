if (!api.isLoggedIn()) { window.location.href = '/login'; }
else { const _u = api.getUser(); if (!_u || _u.role !== 'pharmacy') api.logout(); }

let subscriptionTier = 'basic';
const _staffCache = new Map();

// ── Real-time Socket.IO init ─────────────────────────────────────────────────
// The socket and its `refill_update` listener must exist on window so E2E specs
// can find window._pharmacySocket and inject events. The socket *object* is
// created and exposed as early as the Socket.IO client (`io`) is available.
//
// Resilience: the page's vendor <script> for the Socket.IO client can 404 in
// some deploys (no same-origin client served). When `io` is undefined we load
// the v4.7.5 UMD client ourselves — first from the same-origin vendor path,
// then (if that fails) from a public CDN fetched via `connect-src https:` and
// executed inline (allowed by the page CSP's `script-src 'unsafe-inline'`).
// loadOrders/showToast are hoisted (function decl / global), so referencing
// them from the handler is safe regardless of when the socket initialises.

const SOCKETIO_VENDOR_SRC = '/js/vendor/socket.io.min.js';
const SOCKETIO_CDN_SRC = 'https://cdn.socket.io/4.7.5/socket.io.min.js';

function _initPharmacySocket() {
  if (typeof io === 'undefined' || window._pharmacySocket) return;
  const _socket = io({ auth: { token: typeof api.getToken === 'function' ? api.getToken() : api.token } });
  window._pharmacySocket = _socket;

  _socket.on('notification', (data) => {
    if (data.type === 'order') {
      loadOrders();
      showToast(`New order #${data.orderNumber} received`);
    }
  });

  _socket.on('refill_update', (data) => {
    loadOrders();
    showToast(`Order #${data.orderNumber} updated: ${data.status}`);
  });

  _socket.on('connect_error', (err) => {
    console.error('Socket connection error:', err.message);
  });
}

function _loadScript(src) {
  return new Promise((resolve, reject) => {
    const s = document.createElement('script');
    s.src = src;
    s.async = true;
    s.onload = resolve;
    s.onerror = () => reject(new Error(`failed to load ${src}`));
    document.head.appendChild(s);
  });
}

async function _ensureSocketIoClient() {
  if (typeof io !== 'undefined') { _initPharmacySocket(); return; }
  // 1) Same-origin vendor path (CSP 'self' — works once deployed).
  try { await _loadScript(SOCKETIO_VENDOR_SRC); } catch (e) { /* fall through */ }
  if (typeof io !== 'undefined') { _initPharmacySocket(); return; }
  // 2) Public CDN: fetch text (connect-src https:) + inline eval (script-src 'unsafe-inline').
  try {
    const res = await fetch(SOCKETIO_CDN_SRC);
    if (!res.ok) throw new Error(`CDN ${res.status}`);
    const code = await res.text();
    const s = document.createElement('script');
    s.textContent = code;
    document.head.appendChild(s);
  } catch (e) {
    console.warn('Socket.IO client unavailable — realtime order updates disabled', e);
    return;
  }
  _initPharmacySocket();
}

_ensureSocketIoClient();

document.querySelectorAll('.sidebar nav a[data-tab]').forEach(a => {
  a.addEventListener('click', (e) => {
    e.preventDefault();
    document.querySelectorAll('.sidebar nav a').forEach(l => l.classList.remove('active'));
    a.classList.add('active');
    document.querySelectorAll('main > section').forEach(s => s.style.display = 'none');
    document.getElementById(`tab-${a.dataset.tab}`).style.display = 'block';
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


async function loadProfile() {
  try {
    const info = await api.get('/pharmacy/info');
    subscriptionTier = info.subscription_tier || 'basic';
    const navCrm = document.getElementById('nav-crm');
    if (navCrm) navCrm.style.display = subscriptionTier === 'premium' ? '' : 'none';

    const name = info.name || 'My Pharmacy';
    document.getElementById('pharmacy-name').textContent = name;
    document.getElementById('prof-name').value = name;
    document.getElementById('prof-email').value = info.email || '';
    document.getElementById('prof-phone').value = info.phone || '';
    document.getElementById('prof-address').value = info.address || '';
    initGeoSelects('prof-country', 'prof-city', info.country || '', info.city || '');
    if (info.created_at) document.getElementById('prof-joined').textContent = formatDate(info.created_at);

    renderInventorySection();
    renderSalesSection();
  } catch (e) { console.error('Failed to load profile', e); }
}

function renderInventorySection() {
  const el = document.getElementById('inventory-content');
  if (subscriptionTier !== 'premium') {
    el.innerHTML = `<div style="padding:24px;text-align:center;color:var(--text-secondary)">
      <h3 style="color:var(--secondary)">🔒 Premium Feature</h3>
      <p style="margin:12px 0">Manage your full medication inventory, track stock levels, and automate reorders.</p>
      <button class="btn btn-secondary">Upgrade to Premium — $49.99/mo</button>
    </div>`;
    return;
  }
  el.innerHTML = `
    <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:16px;padding:24px 24px 0">
      <h3 style="margin:0">Stock Items</h3>
      <button class="btn btn-primary btn-sm" onclick="showAddInventoryModal()">+ Add Item</button>
    </div>
    <div class="table-wrap"><table>
      <thead><tr><th>Medication</th><th>Dosage</th><th>Stock</th><th>Price</th><th>Reorder At</th><th>Expiry</th></tr></thead>
      <tbody id="inventory-tbody"></tbody>
    </table></div>`;
  loadInventory();
}

async function loadInventory() {
  try {
    const data = await api.get('/pharmacy/inventory');
    const tbody = document.getElementById('inventory-tbody');
    if (!tbody) return;
    tbody.innerHTML = data.length === 0
      ? '<tr><td colspan="6" style="text-align:center;padding:24px;color:var(--text-secondary)">No inventory items yet.</td></tr>'
      : data.map(i => `<tr>
          <td>${htmlEscape(i.medication_name)}</td>
          <td>${htmlEscape(i.dosage) || '—'}</td>
          <td><span class="badge ${i.quantity_in_stock <= i.reorder_level ? 'badge-warning' : 'badge-success'}">${htmlEscape(i.quantity_in_stock)}</span></td>
          <td>$${parseFloat(i.unit_price || 0).toFixed(2)}</td>
          <td>${htmlEscape(i.reorder_level)}</td>
          <td>${i.expiry_date ? new Date(i.expiry_date).toLocaleDateString() : '—'}</td>
        </tr>`).join('');
  } catch (e) { console.error(e); }
}

function showAddInventoryModal() {
  const overlay = document.createElement('div');
  overlay.className = 'modal-overlay';
  overlay.innerHTML = `<div class="modal">
    <h3>Add Inventory Item</h3>
    <label style="display:flex;flex-direction:column;gap:6px;font-size:14px;margin-bottom:12px">Medication Name *<input id="inv-name" class="input" placeholder="e.g. Amoxicillin"></label>
    <label style="display:flex;flex-direction:column;gap:6px;font-size:14px;margin-bottom:12px">Dosage<input id="inv-dosage" class="input" placeholder="e.g. 500mg"></label>
    <label style="display:flex;flex-direction:column;gap:6px;font-size:14px;margin-bottom:12px">Quantity in Stock *<input id="inv-qty" class="input" type="number" min="0" value="0"></label>
    <label style="display:flex;flex-direction:column;gap:6px;font-size:14px;margin-bottom:12px">Unit Price ($)<input id="inv-price" class="input" type="number" min="0" step="0.01" value="0"></label>
    <label style="display:flex;flex-direction:column;gap:6px;font-size:14px;margin-bottom:12px">Reorder Level<input id="inv-reorder" class="input" type="number" min="0" value="10"></label>
    <label style="display:flex;flex-direction:column;gap:6px;font-size:14px;margin-bottom:12px">Expiry Date<input id="inv-expiry" class="input" type="date"></label>
    <div style="display:flex;gap:8px;margin-top:16px;justify-content:flex-end">
      <button class="btn btn-secondary" onclick="this.closest('.modal-overlay').remove()">Cancel</button>
      <button class="btn btn-primary" onclick="submitInventoryItem(this)">Add Item</button>
    </div>
  </div>`;
  document.body.appendChild(overlay);
}

async function submitInventoryItem(btn) {
  const name = document.getElementById('inv-name').value.trim();
  if (!name) { showToast('Medication name is required', 'error'); return; }
  btn.disabled = true;
  try {
    await api.post('/pharmacy/inventory', {
      medicationName: name,
      dosage: document.getElementById('inv-dosage').value.trim() || undefined,
      quantityInStock: parseInt(document.getElementById('inv-qty').value) || 0,
      unitPrice: parseFloat(document.getElementById('inv-price').value) || 0,
      reorderLevel: parseInt(document.getElementById('inv-reorder').value) || 10,
      expiryDate: document.getElementById('inv-expiry').value || undefined,
    });
    btn.closest('.modal-overlay').remove();
    showToast('Item added');
    loadInventory();
  } catch (e) {
    showToast(e.message || 'Failed to add item', 'error');
    btn.disabled = false;
  }
}

function renderSalesSection() {
  const el = document.getElementById('sales-content');
  if (subscriptionTier !== 'premium') {
    el.innerHTML = `<div style="padding:24px;text-align:center;color:var(--text-secondary)">
      <h3 style="color:var(--secondary)">🔒 Premium Feature</h3>
      <p style="margin:12px 0">Track walk-in sales, manage customer relationships, and view revenue analytics independent of the app.</p>
      <button class="btn btn-secondary">Upgrade to Premium — $49.99/mo</button>
    </div>`;
    return;
  }
  el.innerHTML = `
    <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:16px;padding:24px 24px 0">
      <h3 style="margin:0">Sales Record</h3>
      <button class="btn btn-primary btn-sm" onclick="showAddSaleModal()">+ Record Sale</button>
    </div>
    <div class="table-wrap"><table>
      <thead><tr><th>Date</th><th>Customer</th><th>Items</th><th>Total</th><th>Payment</th></tr></thead>
      <tbody id="sales-tbody"></tbody>
    </table></div>`;
  loadSales();
}

async function loadSales() {
  try {
    const data = await api.get('/pharmacy/sales');
    const tbody = document.getElementById('sales-tbody');
    if (!tbody) return;
    tbody.innerHTML = data.length === 0
      ? '<tr><td colspan="5" style="text-align:center;padding:24px;color:var(--text-secondary)">No sales recorded yet.</td></tr>'
      : data.map(s => {
          const items = typeof s.items === 'string' ? JSON.parse(s.items) : (s.items || []);
          const d = new Date(s.sale_date || s.created_at).toLocaleDateString();
          return `<tr>
            <td>${d}</td>
            <td>${htmlEscape(s.customer_name) || '—'}</td>
            <td>${htmlEscape(items.map(i => i.name).join(', ')) || '—'}</td>
            <td>$${parseFloat(s.total || 0).toFixed(2)}</td>
            <td>${htmlEscape(s.payment_type) || '—'}</td>
          </tr>`;
        }).join('');
  } catch (e) { console.error(e); }
}

function showAddSaleModal() {
  const overlay = document.createElement('div');
  overlay.className = 'modal-overlay';
  overlay.innerHTML = `<div class="modal">
    <h3>Record Walk-in Sale</h3>
    <label style="display:flex;flex-direction:column;gap:6px;font-size:14px;margin-bottom:12px">Customer Name<input id="sale-customer" class="input" placeholder="Optional"></label>
    <label style="display:flex;flex-direction:column;gap:6px;font-size:14px;margin-bottom:12px">Items (comma-separated)<input id="sale-items" class="input" placeholder="e.g. Amoxicillin, Paracetamol"></label>
    <label style="display:flex;flex-direction:column;gap:6px;font-size:14px;margin-bottom:12px">Total Amount ($) *<input id="sale-total" class="input" type="number" min="0" step="0.01" value="0"></label>
    <label style="display:flex;flex-direction:column;gap:6px;font-size:14px;margin-bottom:12px">Payment Type
      <select id="sale-payment" class="input">
        <option value="cash">Cash</option>
        <option value="card">Card</option>
        <option value="insurance">Insurance</option>
      </select>
    </label>
    <div style="display:flex;gap:8px;margin-top:16px;justify-content:flex-end">
      <button class="btn btn-secondary" onclick="this.closest('.modal-overlay').remove()">Cancel</button>
      <button class="btn btn-primary" onclick="submitSale(this)">Record</button>
    </div>
  </div>`;
  document.body.appendChild(overlay);
}

async function submitSale(btn) {
  const total = parseFloat(document.getElementById('sale-total').value);
  if (!total || total <= 0) { showToast('Enter a valid total', 'error'); return; }
  btn.disabled = true;
  const itemNames = document.getElementById('sale-items').value.split(',').map(n => n.trim()).filter(Boolean);
  try {
    await api.post('/pharmacy/sales', {
      customerName: document.getElementById('sale-customer').value.trim() || 'Walk-in',
      items: itemNames.map(name => ({ name })),
      total,
      paymentType: document.getElementById('sale-payment').value,
    });
    btn.closest('.modal-overlay').remove();
    showToast('Sale recorded');
    loadSales();
  } catch (e) {
    showToast(e.message || 'Failed to record sale', 'error');
    btn.disabled = false;
  }
}

async function saveProfile() {
  const btn = document.getElementById('prof-save-btn');
  btn.disabled = true;
  try {
    await api.put('/pharmacy/info', {
      name: document.getElementById('prof-name').value.trim(),
      address: document.getElementById('prof-address').value.trim(),
      city: document.getElementById('prof-city').value.trim(),
      country: document.getElementById('prof-country').value.trim(),
      phone: document.getElementById('prof-phone').value.trim(),
    });
    document.getElementById('pharmacy-name').textContent = document.getElementById('prof-name').value.trim();
    showToast('Profile saved');
  } catch (e) {
    showToast(e.message || 'Failed to save', 'error');
  } finally { btn.disabled = false; }
}

function _orderSkeleton() {
  return Array.from({ length: 5 }, () =>
    `<tr class="sk-row"><td><span class="sk sk-text" style="width:70px"></span></td><td><span class="sk sk-text" style="width:90px"></span></td><td><span class="sk sk-text" style="width:120px"></span></td><td><span class="sk sk-text" style="width:50px"></span></td><td><span class="sk sk-text" style="width:60px"></span></td><td><span class="sk sk-text" style="width:80px"></span></td></tr>`
  ).join('');
}

async function loadOrders() {
  document.getElementById('orders-tbody').innerHTML = _orderSkeleton();
  try {
    // Always fetch fresh. The orders table is a real-time view: it is reloaded
    // on page load, after fulfillOrder(), and from the `refill_update` /
    // `notification` socket handlers. api.get() caches GETs for 60s, so without
    // busting first, a socket-driven reload within that window would be served
    // from a stale cache — firing NO network request and showing outdated order
    // state after a server push. Bust the pharmacy cache so each reload reflects
    // the current server truth (and so the network refetch is observable).
    api._bust('/pharmacy');
    const data = await api.get('/pharmacy/orders');
    document.getElementById('stat-pending').textContent = data.filter(o => o.status === 'pending').length;
    document.getElementById('stat-fulfilled').textContent = data.filter(o => o.status === 'delivered').length;

    const tbody = document.getElementById('orders-tbody');
    tbody.innerHTML = data.map(o => {
      const items = (o.items || []).map(i => {
        const qty = parseInt(i.qty) || 1;
        const dose = i.dosage ? ` ${htmlEscape(i.dosage)}` : '';
        return `${htmlEscape(i.name)}${dose} ×${qty}`;
      }).join(', ');
      return `<tr>
        <td><strong>${htmlEscape(o.order_number)}</strong></td>
        <td>${htmlEscape(o.first_name) || ''} ${htmlEscape(o.last_name) || ''}</td>
        <td>${items}</td>
        <td>$${(parseFloat(o.total) || 0).toFixed(2)}</td>
        <td><span class="badge badge-${o.status === 'pending' ? 'warning' : o.status === 'delivered' ? 'success' : 'info'}">${htmlEscape(o.status)}</span></td>
        <td>
          ${o.status === 'pending' ? `<button class="btn btn-sm btn-secondary" data-action="fulfill" data-order-id="${htmlEscape(String(o.id))}" data-status="confirmed">Confirm</button>` : ''}
          ${o.status === 'pending' || o.status === 'confirmed' ? `<button class="btn btn-sm btn-primary" data-action="fulfill" data-order-id="${htmlEscape(String(o.id))}" data-status="processing">Process</button>` : ''}
          ${o.status === 'processing' ? `<button class="btn btn-sm btn-primary" data-action="fulfill" data-order-id="${htmlEscape(String(o.id))}" data-status="ready">Mark Ready</button>` : ''}
          ${o.status === 'processing' || o.status === 'ready' ? `<button class="btn btn-sm btn-primary" data-action="fulfill" data-order-id="${htmlEscape(String(o.id))}" data-status="delivered">Mark Delivered</button>` : ''}
          ${o.status === 'pending' || o.status === 'confirmed' || o.status === 'processing' ? `<button class="btn btn-sm btn-danger" data-action="fulfill" data-order-id="${htmlEscape(String(o.id))}" data-status="cancelled">Cancel</button>` : ''}
        </td>
      </tr>`;
    }).join('');
  } catch (e) { console.error(e); }
}

// Delegated click — order rows are re-rendered on every loadOrders(), so one
// listener on the static tbody replaces per-row inline onclick handlers.
document.getElementById('orders-tbody')?.addEventListener('click', (e) => {
  const btn = e.target.closest('button[data-action="fulfill"][data-order-id]');
  if (btn) fulfillOrder(btn.dataset.orderId, btn.dataset.status);
});

async function fulfillOrder(id, status) {
  try {
    await api.put(`/pharmacy/orders/${id}/status`, { status });
    loadOrders();
    showToast(`Order ${status}`);
  } catch (e) { showToast(e.message || 'Failed to update order', 'error'); }
}

// Expose functions needed by inline HTML handlers BEFORE any runtime init —
// a failure below (e.g. Socket.IO blocked by CSP) must never kill the buttons.
window.saveProfile = saveProfile;
window.fulfillOrder = fulfillOrder;
window.showAddInventoryModal = showAddInventoryModal;
window.submitInventoryItem = submitInventoryItem;
window.showAddSaleModal = showAddSaleModal;
window.submitSale = submitSale;

loadProfile();
loadOrders();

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
