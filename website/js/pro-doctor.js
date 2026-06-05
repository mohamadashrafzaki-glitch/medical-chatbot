// pro-doctor.js — Pro feature tabs for the Doctor dashboard

async function checkProAccess() {
  try {
    const data = await api.get('/doctors/me');
    const isPro = data.subscription_tier === 'premium';
    const banner = document.getElementById('upgradeBanner');
    if (banner) banner.style.display = isPro ? 'none' : 'flex';
    document.querySelectorAll('[data-pro="true"]').forEach(el => {
      el.style.opacity = isPro ? '1' : '0.5';
      el.style.pointerEvents = isPro ? 'auto' : 'none';
    });
  } catch(e) { /* silent */ }
}

// ── Note Templates ────────────────────────────────────────────────────────────

async function loadNoteTemplates() {
  const tbody = document.getElementById('note-tmpl-tbody');
  if (!tbody) return;
  tbody.innerHTML = '<tr><td colspan="3" style="text-align:center;padding:20px;color:var(--text-tertiary)">Loading…</td></tr>';
  try {
    const data = await api.get('/pro-doctor/note-templates', { bust: true });
    const list = data.templates || data || [];
    if (!list.length) { tbody.innerHTML = '<tr><td colspan="3" style="text-align:center;padding:20px;color:var(--text-tertiary)">No templates yet.</td></tr>'; return; }
    tbody.innerHTML = list.map(t => `
      <tr>
        <td style="font-weight:500">${t.title}</td>
        <td style="color:var(--text-secondary);max-width:320px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap">${t.content || ''}</td>
        <td>
          <button class="btn btn-sm btn-outline" onclick="showNoteTemplateModal(${JSON.stringify(t).replace(/"/g,'&quot;')})">Edit</button>
          <button class="btn btn-sm btn-outline" style="color:var(--error);margin-left:6px" onclick="deleteNoteTemplate('${t.id}')">Delete</button>
        </td>
      </tr>`).join('');
  } catch(e) { tbody.innerHTML = `<tr><td colspan="3" style="text-align:center;padding:20px;color:var(--error)">${e.message}</td></tr>`; }
}

function showNoteTemplateModal(tmpl) {
  document.getElementById('note-tmpl-id').value = tmpl?.id || '';
  document.getElementById('note-tmpl-title').value = tmpl?.title || '';
  document.getElementById('note-tmpl-content').value = tmpl?.content || '';
  document.getElementById('note-tmpl-modal').style.display = 'flex';
}
function hideNoteTemplateModal() { document.getElementById('note-tmpl-modal').style.display = 'none'; }

async function saveNoteTemplate() {
  const id = document.getElementById('note-tmpl-id').value;
  const title = document.getElementById('note-tmpl-title').value.trim();
  const content = document.getElementById('note-tmpl-content').value.trim();
  if (!title) { showToast('Title required', 'error'); return; }
  try {
    if (id) { await api.put(`/pro-doctor/note-templates/${id}`, { title, content }); }
    else { await api.post('/pro-doctor/note-templates', { title, content }); }
    showToast('Template saved');
    hideNoteTemplateModal();
    loadNoteTemplates();
  } catch(e) { showToast(e.message, 'error'); }
}

async function deleteNoteTemplate(id) {
  if (!confirm('Delete this template?')) return;
  try { await api.del(`/pro-doctor/note-templates/${id}`); showToast('Deleted'); loadNoteTemplates(); }
  catch(e) { showToast(e.message, 'error'); }
}

// ── Telemedicine ──────────────────────────────────────────────────────────────

function teleStatusBadge(status) {
  const map = { scheduled: ['#dbeafe','#1e40af'], active: ['#d1fae5','#065f46'], completed: ['#f3f4f6','#374151'], cancelled: ['#fee2e2','#991b1b'] };
  const [bg, color] = map[status] || ['#f3f4f6','#374151'];
  return `<span style="background:${bg};color:${color};font-size:11px;padding:2px 8px;border-radius:4px;font-weight:600">${status}</span>`;
}

async function loadTelemedicine() {
  const el = document.getElementById('tele-list');
  if (!el) return;
  el.innerHTML = '<p style="color:var(--text-tertiary);padding:20px">Loading…</p>';
  try {
    const data = await api.get('/pro-doctor/telemedicine', { bust: true });
    const list = data.sessions || data || [];
    if (!list.length) { el.innerHTML = '<p style="color:var(--text-tertiary);padding:20px">No telemedicine sessions.</p>'; return; }
    el.innerHTML = list.map(s => `
      <div style="border:1px solid var(--border);border-radius:var(--radius);padding:16px;margin-bottom:12px;display:flex;align-items:center;gap:16px">
        <div style="flex:1">
          <div style="font-weight:600;margin-bottom:4px">${formatDate(s.scheduled_at)} — ${s.duration_minutes || '?'} min</div>
          <div style="font-size:13px;color:var(--text-secondary)">${s.session_url ? `<a href="${s.session_url}" target="_blank" style="color:var(--primary)">${s.session_url}</a>` : '—'}</div>
          ${s.appointment_id ? `<div style="font-size:12px;color:var(--text-tertiary);margin-top:4px">Appt #${s.appointment_id}</div>` : ''}
        </div>
        <div>${teleStatusBadge(s.status)}</div>
        <button class="btn btn-sm btn-outline" onclick="showTeleModal(${JSON.stringify(s).replace(/"/g,'&quot;')})">Edit</button>
      </div>`).join('');
  } catch(e) { el.innerHTML = `<p style="color:var(--error);padding:20px">${e.message}</p>`; }
}

function showTeleModal(s) {
  document.getElementById('tele-id').value = s?.id || '';
  document.getElementById('tele-appt-id').value = s?.appointment_id || '';
  document.getElementById('tele-url').value = s?.session_url || '';
  document.getElementById('tele-sched').value = s?.scheduled_at ? s.scheduled_at.slice(0,16) : '';
  document.getElementById('tele-duration').value = s?.duration_minutes || '30';
  document.getElementById('tele-modal').style.display = 'flex';
}
function hideTeleModal() { document.getElementById('tele-modal').style.display = 'none'; }

async function saveTeleSession() {
  const id = document.getElementById('tele-id').value;
  const payload = {
    appointment_id: document.getElementById('tele-appt-id').value || null,
    session_url: document.getElementById('tele-url').value.trim(),
    scheduled_at: document.getElementById('tele-sched').value,
    duration_minutes: parseInt(document.getElementById('tele-duration').value) || 30,
  };
  try {
    if (id) { await api.put(`/pro-doctor/telemedicine/${id}`, payload); }
    else { await api.post('/pro-doctor/telemedicine', payload); }
    showToast('Session saved');
    hideTeleModal();
    loadTelemedicine();
  } catch(e) { showToast(e.message, 'error'); }
}

// ── Waitlist ──────────────────────────────────────────────────────────────────

async function loadWaitlist() {
  const tbody = document.getElementById('waitlist-tbody');
  if (!tbody) return;
  tbody.innerHTML = '<tr><td colspan="5" style="text-align:center;padding:20px;color:var(--text-tertiary)">Loading…</td></tr>';
  try {
    const data = await api.get('/pro-doctor/waitlist', { bust: true });
    const list = data.waitlist || data || [];
    if (!list.length) { tbody.innerHTML = '<tr><td colspan="5" style="text-align:center;padding:20px;color:var(--text-tertiary)">Waitlist is empty.</td></tr>'; return; }
    tbody.innerHTML = list.map(w => `
      <tr>
        <td>${w.patient_id}</td>
        <td>${formatDate(w.preferred_date)}</td>
        <td>${w.preferred_time || '—'}</td>
        <td><span style="background:#dbeafe;color:#1e40af;font-size:11px;padding:2px 8px;border-radius:4px;font-weight:600">${w.status || 'waiting'}</span></td>
        <td><button class="btn btn-sm btn-outline" style="color:var(--error)" onclick="removeWaitlistEntry('${w.id}')">Remove</button></td>
      </tr>`).join('');
  } catch(e) { tbody.innerHTML = `<tr><td colspan="5" style="text-align:center;padding:20px;color:var(--error)">${e.message}</td></tr>`; }
}

async function removeWaitlistEntry(id) {
  if (!confirm('Remove from waitlist?')) return;
  try { await api.del(`/pro-doctor/waitlist/${id}`); showToast('Removed'); loadWaitlist(); }
  catch(e) { showToast(e.message, 'error'); }
}

// ── Insurance Claims ──────────────────────────────────────────────────────────

function claimStatusBadge(status) {
  const map = { submitted: ['#dbeafe','#1e40af'], approved: ['#d1fae5','#065f46'], rejected: ['#fee2e2','#991b1b'], paid: ['#ccfbf1','#0f766e'] };
  const [bg, color] = map[status] || ['#f3f4f6','#374151'];
  return `<span style="background:${bg};color:${color};font-size:11px;padding:2px 8px;border-radius:4px;font-weight:600">${status}</span>`;
}

async function loadInsuranceClaims() {
  const tbody = document.getElementById('claims-tbody');
  if (!tbody) return;
  tbody.innerHTML = '<tr><td colspan="5" style="text-align:center;padding:20px;color:var(--text-tertiary)">Loading…</td></tr>';
  try {
    const data = await api.get('/pro-doctor/insurance-claims', { bust: true });
    const list = data.claims || data || [];
    if (!list.length) { tbody.innerHTML = '<tr><td colspan="5" style="text-align:center;padding:20px;color:var(--text-tertiary)">No claims.</td></tr>'; return; }
    tbody.innerHTML = list.map(c => `
      <tr>
        <td style="font-weight:500">${c.insurer_name || '—'}</td>
        <td style="font-variant-numeric:tabular-nums">$${(parseFloat(c.claim_amount)||0).toFixed(2)}</td>
        <td>${claimStatusBadge(c.status)}</td>
        <td>${formatDate(c.created_at)}</td>
        <td>
          <select class="input" style="padding:4px 8px;font-size:12px" onchange="updateClaimStatus('${c.id}', this.value)">
            <option value="">Update…</option>
            <option value="submitted">Submitted</option>
            <option value="approved">Approved</option>
            <option value="rejected">Rejected</option>
            <option value="paid">Paid</option>
          </select>
        </td>
      </tr>`).join('');
  } catch(e) { tbody.innerHTML = `<tr><td colspan="5" style="text-align:center;padding:20px;color:var(--error)">${e.message}</td></tr>`; }
}

async function updateClaimStatus(id, status) {
  if (!status) return;
  try { await api.put(`/pro-doctor/insurance-claims/${id}`, { status }); showToast('Status updated'); loadInsuranceClaims(); }
  catch(e) { showToast(e.message, 'error'); }
}

function showClaimModal() {
  document.getElementById('claim-insurer').value = '';
  document.getElementById('claim-amount').value = '';
  document.getElementById('claim-modal').style.display = 'flex';
}
function hideClaimModal() { document.getElementById('claim-modal').style.display = 'none'; }

async function saveInsuranceClaim() {
  const insurer_name = document.getElementById('claim-insurer').value.trim();
  const claim_amount = parseFloat(document.getElementById('claim-amount').value) || 0;
  if (!insurer_name || !claim_amount) { showToast('Insurer and amount required', 'error'); return; }
  try {
    await api.post('/pro-doctor/insurance-claims', { insurer_name, claim_amount, status: 'submitted' });
    showToast('Claim submitted');
    hideClaimModal();
    loadInsuranceClaims();
  } catch(e) { showToast(e.message, 'error'); }
}

// ── Revenue Analytics ─────────────────────────────────────────────────────────

async function loadRevenueAnalytics() {
  const el = document.getElementById('revenue-chart');
  if (!el) return;
  const from = document.getElementById('rev-from')?.value || '';
  const to = document.getElementById('rev-to')?.value || '';
  const query = (from && to) ? `?from=${from}&to=${to}` : '';
  el.innerHTML = '<p style="color:var(--text-tertiary);padding:20px">Loading…</p>';
  try {
    const data = await api.get(`/pro-doctor/analytics/revenue${query}`, { bust: true });
    const months = data.months || data || [];
    if (!months.length) { el.innerHTML = '<p style="color:var(--text-tertiary);padding:20px">No revenue data.</p>'; return; }
    const max = Math.max(...months.map(m => parseFloat(m.amount)||0), 1);
    el.innerHTML = `
      <div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(60px,1fr));gap:12px;align-items:end;min-height:160px;padding:16px 0">
        ${months.map(m => {
          const pct = ((parseFloat(m.amount)||0) / max * 100).toFixed(1);
          return `<div style="display:flex;flex-direction:column;align-items:center;gap:6px">
            <span style="font-size:11px;color:var(--text-secondary);font-variant-numeric:tabular-nums">$${(parseFloat(m.amount)||0).toFixed(0)}</span>
            <div style="width:100%;background:var(--primary);border-radius:4px 4px 0 0;height:${pct}%;min-height:4px;transition:height .3s"></div>
            <span style="font-size:11px;color:var(--text-tertiary)">${m.month || m.label || ''}</span>
          </div>`;
        }).join('')}
      </div>`;
  } catch(e) { el.innerHTML = `<p style="color:var(--error);padding:20px">${e.message}</p>`; }
}

// ── Init ──────────────────────────────────────────────────────────────────────

document.addEventListener('DOMContentLoaded', () => {
  checkProAccess();

  // Tab switching for pro tabs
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
      if (target === 'note-templates') loadNoteTemplates();
      else if (target === 'telemedicine') loadTelemedicine();
      else if (target === 'waitlist') loadWaitlist();
      else if (target === 'claims') loadInsuranceClaims();
      else if (target === 'revenue') loadRevenueAnalytics();
      else if (target === 'billing') initBilling();
    });
  });

  document.getElementById('rev-apply')?.addEventListener('click', loadRevenueAnalytics);
});
