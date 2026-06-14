/**
 * MedicationBuilder — structured medication form for the doctor portal.
 * Replaces free-text textarea with guided, validated input.
 *
 * Usage:
 *   const builder = new MedicationBuilder('container-id');
 *   builder.getMedications()   → Array of validated medication objects
 *   builder.reset()            → Clear all medications
 */

const MB_ROUTE_UNITS = {
  tablet:    ['mg','mcg','g'],
  capsule:   ['mg','mcg','g'],
  liquid:    ['ml','mg','tsp'],
  injection: ['ml','mg','units'],
  patch:     ['mcg','mg'],
  drops:     ['drops','ml'],
};

const MB_ROUTES  = ['tablet','capsule','liquid','injection','patch','drops'];
const MB_MEALS   = ['Before Breakfast','After Breakfast','Before Lunch','After Lunch','Before Dinner','After Dinner'];
const MB_MEAL_KEYS = ['beforeBreakfast','afterBreakfast','beforeLunch','afterLunch','beforeDinner','afterDinner'];
const MAX_QTY    = 50;
const WARN_QTY   = 20;

class MedicationBuilder {
  constructor(containerId) {
    this._container = document.getElementById(containerId);
    this._meds = [];   // { id, state }  where state is the current field values
    this._nextId = 1;
    this._render();
  }

  // ── Public API ─────────────────────────────────────────────────────────────

  /** Returns validated medications or null if any have errors. */
  getMedications() {
    const results = [];
    let valid = true;
    this._meds.forEach(({ id, state }) => {
      const errors = this._validate(state);
      this._showErrors(id, errors);
      if (Object.keys(errors).length > 0) { valid = false; return; }
      results.push(this._buildPayload(state));
    });
    return valid ? results : null;
  }

  reset() {
    this._meds = [];
    this._nextId = 1;
    this._render();
  }

  // ── Rendering ─────────────────────────────────────────────────────────────

  _render() {
    this._container.innerHTML = '';
    this._meds.forEach(({ id, state }) => {
      this._container.appendChild(this._renderCard(id, state));
    });
    const addBtn = document.createElement('button');
    addBtn.type = 'button';
    addBtn.className = 'btn btn-outline btn-sm';
    addBtn.style.cssText = 'margin-top:8px;width:100%';
    addBtn.innerHTML = '+ Add Medication';
    addBtn.onclick = () => this._addMed();
    this._container.appendChild(addBtn);
  }

  _addMed() {
    const id = this._nextId++;
    this._meds.push({
      id,
      state: {
        name: '', route: 'tablet', dosageType: 'quantity',
        quantity: '', amount: '', unit: 'mg',
        freqType: 'meals', meals: [], intervalHours: '8', dailyTimes: '1',
        durationType: 'ongoing', durationDays: '', durationDate: '',
      },
    });
    this._render();
  }

  _removeMed(id) {
    this._meds = this._meds.filter(m => m.id !== id);
    this._render();
  }

  _update(id, field, value) {
    const med = this._meds.find(m => m.id === id);
    if (!med) return;
    med.state[field] = value;
    // Re-render only this card's reactive sections
    this._rerenderCard(id, med.state);
  }

  _renderCard(id, state) {
    const div = document.createElement('div');
    div.id = `mb-card-${id}`;
    div.style.cssText = 'border:1px solid var(--border);border-radius:10px;padding:16px;margin-bottom:12px;background:var(--surface-raised)';
    div.innerHTML = this._cardHtml(id, state);
    this._bindCard(div, id, state);
    return div;
  }

  _rerenderCard(id, state) {
    const existing = document.getElementById(`mb-card-${id}`);
    if (!existing) return;
    const fresh = this._renderCard(id, state);
    existing.replaceWith(fresh);
  }

  _cardHtml(id, state) {
    const routeOpts = MB_ROUTES.map(r =>
      `<option value="${r}" ${state.route === r ? 'selected' : ''}>${r.charAt(0).toUpperCase()+r.slice(1)}</option>`
    ).join('');

    const units = MB_ROUTE_UNITS[state.route] || ['mg'];
    const unitOpts = units.map(u =>
      `<option value="${u}" ${state.unit === u ? 'selected' : ''}>${u}</option>`
    ).join('');

    const mealsHtml = MB_MEALS.map((label, i) => {
      const key = MB_MEAL_KEYS[i];
      const chk = state.meals.includes(key) ? 'checked' : '';
      return `<label style="display:flex;align-items:center;gap:8px;font-size:14px;padding:4px 0;cursor:pointer">
        <input type="checkbox" ${chk} onchange="window.__mbInst_${id}.toggleMeal('${key}',this.checked)"
          style="accent-color:var(--primary)"> ${label}
      </label>`;
    }).join('');

    const showQty    = state.dosageType === 'quantity';
    const showDosage = state.dosageType === 'dosage';
    const showMeals  = state.freqType === 'meals';
    const showInt    = state.freqType === 'interval';
    const showDaily  = state.freqType === 'daily';
    const showDays   = state.durationType === 'days';
    const showDate   = state.durationType === 'untilDate';

    return `
      <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:12px">
        <strong style="font-size:14px">Medication</strong>
        <button type="button" onclick="window.__mbInst_${id}.remove()"
          style="background:none;border:none;cursor:pointer;color:var(--text-secondary);font-size:18px;line-height:1" title="Remove">×</button>
      </div>

      <!-- Name -->
      <div class="form-group" style="margin-bottom:10px">
        <label style="font-size:13px;font-weight:600;margin-bottom:4px;display:block">Medication Name *</label>
        <input id="mb-name-${id}" type="text" class="input" value="${_esc(state.name)}"
          placeholder="e.g. Paracetamol, Amoxicillin"
          oninput="window.__mbInst_${id}.setField('name',this.value)"
          autocomplete="off"
          style="position:relative">
        <div id="mb-suggest-${id}" style="display:none;position:absolute;background:var(--surface);border:1px solid var(--border);border-radius:8px;z-index:100;max-height:180px;overflow-y:auto;box-shadow:0 4px 16px rgba(0,0,0,.12)"></div>
        <div id="mb-err-name-${id}" class="mb-field-error" style="color:var(--danger);font-size:12px;margin-top:2px;display:none"></div>
      </div>

      <!-- Route -->
      <div class="form-group" style="margin-bottom:10px">
        <label style="font-size:13px;font-weight:600;margin-bottom:4px;display:block">Form / Route</label>
        <select class="input" onchange="window.__mbInst_${id}.setField('route',this.value)">${routeOpts}</select>
        <div id="mb-err-route-${id}" class="mb-field-error" style="color:var(--danger);font-size:12px;margin-top:2px;display:none"></div>
      </div>

      <!-- Dosage type toggle -->
      <div style="display:flex;gap:8px;margin-bottom:10px">
        <button type="button" onclick="window.__mbInst_${id}.setField('dosageType','quantity')"
          class="btn btn-sm ${showQty ? 'btn-primary' : 'btn-outline'}">Quantity</button>
        <button type="button" onclick="window.__mbInst_${id}.setField('dosageType','dosage')"
          class="btn btn-sm ${showDosage ? 'btn-primary' : 'btn-outline'}">Dosage</button>
      </div>

      <!-- Quantity -->
      <div style="display:${showQty ? 'block' : 'none'};margin-bottom:10px">
        <label style="font-size:13px;font-weight:600;margin-bottom:4px;display:block">Number of units</label>
        <input type="number" min="0.5" step="0.5" class="input" value="${_esc(state.quantity)}"
          oninput="window.__mbInst_${id}.setField('quantity',this.value)" placeholder="e.g. 2">
        <div id="mb-warn-qty-${id}" style="color:#92400e;background:#fef3c7;border:1px solid #f59e0b;border-radius:6px;padding:6px 10px;font-size:12px;margin-top:4px;display:${state.quantity > WARN_QTY && state.quantity <= MAX_QTY ? 'block' : 'none'}">
          ⚠ High quantity — verify with doctor
        </div>
        <div id="mb-err-quantity-${id}" class="mb-field-error" style="color:var(--danger);font-size:12px;margin-top:2px;display:none"></div>
      </div>

      <!-- Dosage amount + unit -->
      <div style="display:${showDosage ? 'flex' : 'none'};gap:8px;margin-bottom:10px;align-items:flex-start">
        <div style="flex:2">
          <label style="font-size:13px;font-weight:600;margin-bottom:4px;display:block">Amount</label>
          <input type="number" min="0" class="input" value="${_esc(state.amount)}"
            oninput="window.__mbInst_${id}.setField('amount',this.value)" placeholder="e.g. 500">
          <div id="mb-err-amount-${id}" class="mb-field-error" style="color:var(--danger);font-size:12px;margin-top:2px;display:none"></div>
        </div>
        <div style="flex:1">
          <label style="font-size:13px;font-weight:600;margin-bottom:4px;display:block">Unit</label>
          <select class="input" onchange="window.__mbInst_${id}.setField('unit',this.value)">${unitOpts}</select>
        </div>
      </div>

      <!-- Frequency tabs -->
      <div style="margin-bottom:10px">
        <label style="font-size:13px;font-weight:600;margin-bottom:6px;display:block">Frequency</label>
        <div style="display:flex;gap:6px;margin-bottom:10px">
          ${['meals','interval','daily'].map(t => `
            <button type="button" onclick="window.__mbInst_${id}.setField('freqType','${t}')"
              class="btn btn-sm ${state.freqType === t ? 'btn-primary' : 'btn-outline'}">
              ${t.charAt(0).toUpperCase()+t.slice(1)}
            </button>`).join('')}
        </div>
        <div id="mb-err-freq-${id}" class="mb-field-error" style="color:var(--danger);font-size:12px;margin-top:2px;display:none"></div>
        <!-- Meals -->
        <div style="display:${showMeals ? 'block' : 'none'}">${mealsHtml}</div>
        <!-- Interval -->
        <div style="display:${showInt ? 'flex' : 'none'};align-items:center;gap:10px">
          <span style="font-size:14px">Every</span>
          <input type="number" min="1" max="24" class="input" value="${_esc(state.intervalHours)}"
            oninput="window.__mbInst_${id}.setField('intervalHours',this.value)"
            style="width:80px">
          <span style="font-size:14px">hours</span>
          <div id="mb-err-interval-${id}" class="mb-field-error" style="color:var(--danger);font-size:12px;display:none"></div>
        </div>
        <!-- Daily -->
        <div style="display:${showDaily ? 'flex' : 'none'};align-items:center;gap:10px">
          <span style="font-size:14px">Take</span>
          <input type="number" min="1" max="12" class="input" value="${_esc(state.dailyTimes)}"
            oninput="window.__mbInst_${id}.setField('dailyTimes',this.value)"
            style="width:80px">
          <span style="font-size:14px">times a day</span>
          <div id="mb-err-daily-${id}" class="mb-field-error" style="color:var(--danger);font-size:12px;display:none"></div>
        </div>
      </div>

      <!-- Duration -->
      <div>
        <label style="font-size:13px;font-weight:600;margin-bottom:6px;display:block">Duration</label>
        <select class="input" onchange="window.__mbInst_${id}.setField('durationType',this.value)" style="margin-bottom:8px">
          <option value="ongoing"   ${state.durationType==='ongoing'   ? 'selected':''}>Ongoing / Chronic</option>
          <option value="days"      ${state.durationType==='days'      ? 'selected':''}>For a number of days</option>
          <option value="untilDate" ${state.durationType==='untilDate' ? 'selected':''}>Until a specific date</option>
        </select>
        <div style="display:${showDays ? 'flex' : 'none'};align-items:center;gap:10px">
          <span style="font-size:14px">For</span>
          <input type="number" min="1" max="730" class="input" value="${_esc(state.durationDays)}"
            oninput="window.__mbInst_${id}.setField('durationDays',this.value)"
            style="width:100px">
          <span style="font-size:14px">days</span>
          <div id="mb-err-days-${id}" class="mb-field-error" style="color:var(--danger);font-size:12px;display:none"></div>
        </div>
        <div style="display:${showDate ? 'flex' : 'none'};align-items:center;gap:10px">
          <label style="font-size:14px">End date:</label>
          <input type="date" class="input" value="${_esc(state.durationDate)}"
            onchange="window.__mbInst_${id}.setField('durationDate',this.value)"
            min="${new Date().toISOString().split('T')[0]}"
            style="width:180px">
          <div id="mb-err-date-${id}" class="mb-field-error" style="color:var(--danger);font-size:12px;display:none"></div>
        </div>
      </div>
    `;
  }

  _bindCard(div, id, state) {
    // Expose instance methods as globals keyed by card id for inline handlers
    window[`__mbInst_${id}`] = {
      remove:     () => this._removeMed(id),
      setField:   (f, v) => this._update(id, f, v),
      toggleMeal: (key, checked) => {
        const med = this._meds.find(m => m.id === id);
        if (!med) return;
        if (checked) { if (!med.state.meals.includes(key)) med.state.meals.push(key); }
        else { med.state.meals = med.state.meals.filter(k => k !== key); }
        // Don't full re-render — just clear error if meals now non-empty
        if (med.state.meals.length > 0) {
          const errEl = div.querySelector('#mb-err-freq-' + id);
          if (errEl) errEl.style.display = 'none';
        }
      },
    };

    // Autocomplete for name field
    const nameInput = div.querySelector(`#mb-name-${id}`);
    const suggestBox = div.querySelector(`#mb-suggest-${id}`);
    if (nameInput && suggestBox) {
      let _debounce;
      nameInput.addEventListener('input', () => {
        clearTimeout(_debounce);
        const q = nameInput.value.trim();
        if (q.length < 2) { suggestBox.style.display = 'none'; return; }
        _debounce = setTimeout(async () => {
          try {
            const res = await api.get(`/medications/search?q=${encodeURIComponent(q)}&limit=8`);
            const results = res.results || [];
            if (!results.length) { suggestBox.style.display = 'none'; return; }
            suggestBox.innerHTML = results.map(r =>
              `<div style="padding:8px 12px;cursor:pointer;font-size:14px;border-bottom:1px solid var(--border)"
                    onmouseover="this.style.background='var(--surface-raised)'"
                    onmouseout="this.style.background=''"
                    onmousedown="event.preventDefault()"
                    onclick="document.getElementById('mb-name-${id}').value='${_esc(r)}';
                             window.__mbInst_${id}.setField('name','${_esc(r)}');
                             document.getElementById('mb-suggest-${id}').style.display='none'">
                💊 ${htmlEscape(r)}
              </div>`
            ).join('');
            // Position relative to the input
            suggestBox.style.cssText = `display:block;position:absolute;background:var(--surface);border:1px solid var(--border);border-radius:8px;z-index:1000;min-width:240px;box-shadow:0 4px 16px rgba(0,0,0,.12)`;
          } catch (_) { suggestBox.style.display = 'none'; }
        }, 300);
      });
      nameInput.addEventListener('blur', () => {
        setTimeout(() => { suggestBox.style.display = 'none'; }, 200);
      });
    }
  }

  // ── Validation ─────────────────────────────────────────────────────────────

  _validate(state) {
    const e = {};
    if (!state.name.trim())            e.name = 'Medication name required';
    if (state.dosageType === 'quantity') {
      const q = parseFloat(state.quantity);
      if (!q || q <= 0)               e.quantity = 'Enter a valid quantity';
      else if (q > MAX_QTY)           e.quantity = `Quantity exceeds safe limit (${MAX_QTY})`;
    } else {
      const a = parseFloat(state.amount);
      if (!a || a <= 0)               e.amount = 'Enter a valid amount';
    }
    if (state.freqType === 'meals' && !state.meals.length) e.freq = 'Select at least one meal';
    if (state.freqType === 'interval') {
      const h = parseInt(state.intervalHours);
      if (!h || h < 1)               e.interval = 'Minimum 1 hour';
      else if (h > 24)               e.interval = 'Maximum 24 hours';
    }
    if (state.freqType === 'daily') {
      const t = parseInt(state.dailyTimes);
      if (!t || t < 1)               e.daily = 'Minimum 1 time per day';
      else if (t > 12)               e.daily = 'Maximum 12 times per day';
    }
    if (state.durationType === 'days') {
      const d = parseInt(state.durationDays);
      if (!d || d < 1)               e.days = 'Enter number of days';
      else if (d > 730)              e.days = 'Maximum 730 days';
    }
    if (state.durationType === 'untilDate') {
      if (!state.durationDate)       e.date = 'Select a date';
      else if (new Date(state.durationDate) <= new Date()) e.date = 'Date must be in the future';
    }
    return e;
  }

  _showErrors(id, errors) {
    const show = (elId, msg) => {
      const el = document.getElementById(elId);
      if (!el) return;
      el.textContent = msg || '';
      el.style.display = msg ? 'block' : 'none';
    };
    show(`mb-err-name-${id}`,     errors.name);
    show(`mb-err-quantity-${id}`, errors.quantity);
    show(`mb-err-amount-${id}`,   errors.amount);
    show(`mb-err-freq-${id}`,     errors.freq);
    show(`mb-err-interval-${id}`, errors.interval);
    show(`mb-err-daily-${id}`,    errors.daily);
    show(`mb-err-days-${id}`,     errors.days);
    show(`mb-err-date-${id}`,     errors.date);
  }

  // ── Payload ────────────────────────────────────────────────────────────────

  _buildPayload(state) {
    const dosage    = state.dosageType === 'quantity'
      ? `${state.quantity} ${state.route}`
      : `${state.amount} ${state.unit}`;
    const frequency = state.freqType === 'meals'
      ? state.meals.map(k => MB_MEALS[MB_MEAL_KEYS.indexOf(k)]).join(', ')
      : state.freqType === 'interval'
        ? `Every ${state.intervalHours}h`
        : `${state.dailyTimes}x daily`;

    return {
      name: state.name.trim(),
      dosage, frequency,
      route:           state.route,
      dosage_type:     state.dosageType,
      quantity:        state.dosageType === 'quantity' ? parseFloat(state.quantity) : null,
      dosage_amount:   state.dosageType === 'dosage'   ? parseFloat(state.amount)   : null,
      dosage_unit:     state.dosageType === 'dosage'   ? state.unit                 : null,
      frequency_type:  state.freqType,
      meals:           state.freqType === 'meals'    ? [...state.meals]   : null,
      interval_hours:  state.freqType === 'interval' ? parseInt(state.intervalHours) : null,
      daily_times:     state.freqType === 'daily'    ? parseInt(state.dailyTimes)    : null,
      duration_type:   state.durationType,
      duration_days:   state.durationType === 'days'      ? parseInt(state.durationDays) : null,
      duration_date:   state.durationType === 'untilDate' ? state.durationDate            : null,
    };
  }
}

// Helper — safe HTML escaping for inline attributes
function _esc(v) {
  return String(v ?? '').replace(/'/g,"&#39;").replace(/"/g,'&quot;');
}
