// billing.js — shared invoice/billing module for all Pro provider dashboards
// All fetch via apiClient.request(). All arithmetic: (parseFloat(x)||0).toFixed(2)

const PRO_BADGE = `<span style="font-size:10px;background:rgba(13,148,136,.3);color:#2dd4bf;padding:1px 6px;border-radius:4px;margin-left:auto">PRO</span>`;

function billingStatusBadge(status) {
  const map = { paid: ['#d1fae5','#065f46'], unpaid: ['#fef3c7','#92400e'], overdue: ['#fee2e2','#991b1b'], cancelled: ['#f3f4f6','#374151'] };
  const [bg, color] = map[status] || ['#f3f4f6','#374151'];
  return `<span style="background:${bg};color:${color};font-size:11px;padding:2px 8px;border-radius:4px;font-weight:600;font-variant-numeric:tabular-nums">${status}</span>`;
}

async function loadBillingRevenueSummary() {
  const el = document.getElementById('billing-revenue-summary');
  if (!el) return;
  el.innerHTML = '<span style="color:var(--text-tertiary);font-size:13px">Loading…</span>';
  try {
    const data = await api.get('/billing/analytics/revenue', { bust: true });
    const mtd = (parseFloat(data.mtd_revenue) || 0).toFixed(2);
    const ytd = (parseFloat(data.ytd_revenue) || 0).toFixed(2);
    const pending = (parseFloat(data.pending_amount) || 0).toFixed(2);
    el.innerHTML = `
      <div class="stats-grid" style="margin-bottom:0">
        <div class="stat-card"><div><div class="value font-mono" style="font-variant-numeric:tabular-nums">$${mtd}</div><div class="label">MTD Revenue</div></div></div>
        <div class="stat-card"><div><div class="value font-mono" style="font-variant-numeric:tabular-nums">$${ytd}</div><div class="label">YTD Revenue</div></div></div>
        <div class="stat-card"><div><div class="value font-mono" style="font-variant-numeric:tabular-nums">$${pending}</div><div class="label">Pending</div></div></div>
      </div>`;
  } catch(e) { el.innerHTML = '<span style="color:var(--text-tertiary);font-size:13px">Failed to load revenue summary.</span>'; }
}

async function loadInvoices(statusFilter = '') {
  const tbody = document.getElementById('billing-invoices-tbody');
  if (!tbody) return;
  tbody.innerHTML = '<tr><td colspan="7" style="text-align:center;padding:20px;color:var(--text-tertiary)">Loading…</td></tr>';
  try {
    const path = statusFilter ? `/billing/invoices?status=${statusFilter}` : '/billing/invoices';
    const data = await api.get(path, { bust: true });
    const list = data.invoices || data || [];
    if (!list.length) { tbody.innerHTML = '<tr><td colspan="7" style="text-align:center;padding:20px;color:var(--text-tertiary)">No invoices found.</td></tr>'; return; }
    tbody.innerHTML = list.map(inv => `
      <tr>
        <td style="font-variant-numeric:tabular-nums;font-weight:600">${htmlEscape(inv.invoice_number) || '—'}</td>
        <td>${htmlEscape(String(inv.patient_id || '')) || '—'}</td>
        <td style="font-variant-numeric:tabular-nums">$${(parseFloat(inv.total_amount)||0).toFixed(2)}</td>
        <td>${billingStatusBadge(inv.status)}</td>
        <td>${formatDate(inv.due_date)}</td>
        <td>${inv.paid_at ? formatDate(inv.paid_at) : '—'}</td>
        <td>
          ${inv.status !== 'paid' ? `<button class="btn btn-sm btn-outline" onclick="markInvoicePaid('${inv.id}')">Mark Paid</button>` : ''}
        </td>
      </tr>`).join('');
  } catch(e) { tbody.innerHTML = `<tr><td colspan="7" style="text-align:center;padding:20px;color:var(--error)">${e.message}</td></tr>`; }
}

async function markInvoicePaid(id) {
  try {
    await api.put(`/billing/invoices/${id}/pay`, {});
    showToast('Invoice marked as paid');
    loadInvoices(document.getElementById('billing-status-filter')?.value || '');
    loadBillingRevenueSummary();
  } catch(e) { showToast(e.message, 'error'); }
}

function showNewInvoiceModal() {
  document.getElementById('inv-patient').value = '';
  document.getElementById('inv-due-date').value = '';
  document.getElementById('inv-tax-rate').value = '0';
  document.getElementById('inv-notes').value = '';
  document.getElementById('inv-items-body').innerHTML = '';
  addInvoiceItem();
  updateInvoiceTotal();
  document.getElementById('invoice-modal').style.display = 'flex';
}

function hideInvoiceModal() { document.getElementById('invoice-modal').style.display = 'none'; }

function addInvoiceItem() {
  const tbody = document.getElementById('inv-items-body');
  const row = document.createElement('tr');
  row.innerHTML = `
    <td><input class="input" style="width:100%;min-width:120px" type="text" placeholder="Description" oninput="updateInvoiceTotal()"></td>
    <td><input class="input inv-qty" style="width:70px;font-variant-numeric:tabular-nums" type="number" min="1" value="1" oninput="updateInvoiceTotal()"></td>
    <td><input class="input inv-price" style="width:90px;font-variant-numeric:tabular-nums" type="number" min="0" step="0.01" placeholder="0.00" oninput="updateInvoiceTotal()"></td>
    <td style="font-variant-numeric:tabular-nums" class="inv-subtotal">$0.00</td>
    <td><button type="button" style="background:none;border:none;cursor:pointer;color:var(--error)" onclick="this.closest('tr').remove();updateInvoiceTotal()">✕</button></td>`;
  tbody.appendChild(row);
}

function updateInvoiceTotal() {
  let subtotal = 0;
  document.querySelectorAll('#inv-items-body tr').forEach(row => {
    const qty = parseFloat(row.querySelector('.inv-qty')?.value) || 0;
    const price = parseFloat(row.querySelector('.inv-price')?.value) || 0;
    const rowTotal = qty * price;
    const sub = row.querySelector('.inv-subtotal');
    if (sub) sub.textContent = `$${rowTotal.toFixed(2)}`;
    subtotal += rowTotal;
  });
  const taxRate = parseFloat(document.getElementById('inv-tax-rate')?.value) || 0;
  const tax = subtotal * taxRate / 100;
  const total = subtotal + tax;
  const el = document.getElementById('inv-total-preview');
  if (el) el.textContent = `$${total.toFixed(2)}`;
}

async function submitNewInvoice() {
  const patient_id = document.getElementById('inv-patient').value.trim();
  const due_date = document.getElementById('inv-due-date').value;
  const tax_rate = parseFloat(document.getElementById('inv-tax-rate').value) || 0;
  const notes = document.getElementById('inv-notes').value.trim();
  if (!patient_id) { showToast('Patient ID is required', 'error'); return; }
  const items = [];
  document.querySelectorAll('#inv-items-body tr').forEach(row => {
    const inputs = row.querySelectorAll('input');
    items.push({ description: inputs[0].value, quantity: parseFloat(inputs[1].value)||1, unit_price: parseFloat(inputs[2].value)||0 });
  });
  if (!items.length) { showToast('Add at least one line item', 'error'); return; }
  try {
    await api.post('/billing/invoices', { patient_id, due_date, tax_rate, notes, items });
    showToast('Invoice created');
    hideInvoiceModal();
    loadInvoices();
    loadBillingRevenueSummary();
  } catch(e) { showToast(e.message, 'error'); }
}

function initBilling() {
  const filterEl = document.getElementById('billing-status-filter');
  if (filterEl) filterEl.addEventListener('change', () => loadInvoices(filterEl.value));
  loadBillingRevenueSummary();
  loadInvoices();
}
