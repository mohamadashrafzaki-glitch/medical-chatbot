/**
 * MedicationBuilder — structured medication form for the doctor portal.
 *
 * Usage:
 *   const builder = new MedicationBuilder('container-id');
 *   builder.getMedications()  → Array of validated medication objects or null
 *   builder.reset()           → Clear and restart with one blank card
 *
 * Uses closure-based addEventListener only — no window globals, no inline handlers.
 */

const MB_ROUTE_UNITS = {
  tablet:    ['mg','mcg','g'],
  capsule:   ['mg','mcg','g'],
  liquid:    ['ml','mg','tsp'],
  injection: ['ml','mg','units'],
  patch:     ['mcg','mg'],
  drops:     ['drops','ml'],
};

const MB_ROUTES    = ['tablet','capsule','liquid','injection','patch','drops'];
const MB_MEALS     = ['Before Breakfast','After Breakfast','Before Lunch','After Lunch','Before Dinner','After Dinner'];
const MB_MEAL_KEYS = ['beforeBreakfast','afterBreakfast','beforeLunch','afterLunch','beforeDinner','afterDinner'];
const MAX_QTY  = 50;
const WARN_QTY = 20;

class MedicationBuilder {
  constructor(containerId) {
    this._container = document.getElementById(containerId);
    this._meds   = [];
    this._nextId = 1;
    this._addMed();
  }

  // ── Public API ────────────────────────────────────────────────────────────

  getMedications() {
    const results = [];
    let valid = true;
    this._meds.forEach(m => {
      const errors = this._validate(m.state);
      this._showErrors(m.card, errors);
      if (Object.keys(errors).length) { valid = false; return; }
      results.push(this._buildPayload(m.state));
    });
    return valid ? results : null;
  }

  reset() {
    this._meds   = [];
    this._nextId = 1;
    this._addMed();
  }

  // ── Internal ──────────────────────────────────────────────────────────────

  _addMed() {
    const id    = this._nextId++;
    const state = {
      name: '', route: 'tablet', dosageType: 'quantity',
      quantity: '', amount: '', unit: 'mg',
      freqType: 'meals', meals: [], intervalHours: '8', dailyTimes: '1',
      durationType: 'ongoing', durationDays: '', durationDate: '',
      price: '', instructions: '',
    };
    const card = this._buildCard(id, state);
    this._meds.push({ id, state, card });
    this._syncContainer();
  }

  _removeMed(id) {
    this._meds = this._meds.filter(m => m.id !== id);
    this._syncContainer();
  }

  _syncContainer() {
    this._container.innerHTML = '';
    this._meds.forEach(m => this._container.appendChild(m.card));
    const addBtn = document.createElement('button');
    addBtn.type        = 'button';
    addBtn.className   = 'btn btn-outline btn-sm';
    addBtn.style.cssText = 'margin-top:8px;width:100%';
    addBtn.textContent = '+ Add Medication';
    addBtn.addEventListener('click', () => this._addMed());
    this._container.appendChild(addBtn);
  }

  // Build a card DOM element with all listeners attached — no re-render needed,
  // sections are shown/hidden in-place by updating display style directly.
  _buildCard(id, state) {
    const card = document.createElement('div');
    card.style.cssText = 'border:1px solid var(--border);border-radius:10px;padding:16px;margin-bottom:12px;background:var(--surface-raised)';

    // ── header ──────────────────────────────────────────────────────────────
    const header = this._el('div', 'display:flex;justify-content:space-between;align-items:center;margin-bottom:12px');
    const title  = this._el('strong', 'font-size:14px');
    title.textContent = 'Medication';
    const removeBtn = this._el('button', '');
    removeBtn.type = 'button';
    removeBtn.title = 'Remove';
    removeBtn.innerHTML = '&times;';
    removeBtn.style.cssText = 'background:none;border:none;cursor:pointer;color:var(--text-secondary);font-size:18px;line-height:1';
    removeBtn.addEventListener('click', () => this._removeMed(id));
    header.append(title, removeBtn);
    card.appendChild(header);

    // ── name ────────────────────────────────────────────────────────────────
    const nameGroup = this._el('div', 'margin-bottom:10px;position:relative');
    const nameLbl   = this._el('label', 'font-size:13px;font-weight:600;margin-bottom:4px;display:block');
    nameLbl.textContent = 'Medication Name *';
    const nameInput = this._el('input', '');
    nameInput.type = 'text'; nameInput.className = 'input';
    nameInput.value = state.name; nameInput.placeholder = 'e.g. Paracetamol, Amoxicillin';
    nameInput.autocomplete = 'off';
    const suggestBox = this._el('div', 'display:none;position:absolute;left:0;right:0;background:var(--surface);border:1px solid var(--border);border-radius:8px;z-index:1000;max-height:180px;overflow-y:auto;box-shadow:0 4px 16px rgba(0,0,0,.12)');
    const nameErr = this._errEl();
    nameInput.addEventListener('input', () => {
      state.name = nameInput.value;
      this._autocomplete(nameInput, suggestBox, (val) => {
        nameInput.value = val; state.name = val; suggestBox.style.display = 'none';
      });
    });
    nameInput.addEventListener('blur', () => setTimeout(() => { suggestBox.style.display = 'none'; }, 200));
    nameGroup.append(nameLbl, nameInput, suggestBox, nameErr);
    card.appendChild(nameGroup);

    // ── route ───────────────────────────────────────────────────────────────
    const routeGroup = this._el('div', 'margin-bottom:10px');
    const routeLbl   = this._el('label', 'font-size:13px;font-weight:600;margin-bottom:4px;display:block');
    routeLbl.textContent = 'Form / Route';
    const routeSel = this._el('select', '');
    routeSel.setAttribute('aria-label', 'Medication form');
    routeSel.className = 'input';
    MB_ROUTES.forEach(r => {
      const opt = document.createElement('option');
      opt.value = r; opt.textContent = r[0].toUpperCase() + r.slice(1);
      if (r === state.route) opt.selected = true;
      routeSel.appendChild(opt);
    });
    routeSel.addEventListener('change', () => {
      state.route = routeSel.value;
      const units = MB_ROUTE_UNITS[state.route] || ['mg'];
      if (!units.includes(state.unit)) state.unit = units[0];
      this._syncUnitSel(unitSel, state.route, state.unit);
    });
    routeGroup.append(routeLbl, routeSel);
    card.appendChild(routeGroup);

    // ── dosage type toggle ──────────────────────────────────────────────────
    const doseToggle = this._el('div', 'display:flex;gap:8px;margin-bottom:10px');
    const qtyBtn  = this._btn('Quantity',  () => { state.dosageType = 'quantity'; this._syncDosage(state, qtySection, doseSection, qtyBtn, doseBtn); });
    const doseBtn = this._btn('Dosage',    () => { state.dosageType = 'dosage';   this._syncDosage(state, qtySection, doseSection, qtyBtn, doseBtn); });
    doseToggle.append(qtyBtn, doseBtn);
    card.appendChild(doseToggle);

    // ── quantity section ────────────────────────────────────────────────────
    const qtySection = this._el('div', 'margin-bottom:10px');
    const qtyLbl     = this._el('label', 'font-size:13px;font-weight:600;margin-bottom:4px;display:block');
    qtyLbl.textContent = 'Number of units';
    const qtyInput = this._el('input', '');
    qtyInput.type = 'number'; qtyInput.min = '0.5'; qtyInput.step = '0.5';
    qtyInput.className = 'input'; qtyInput.value = state.quantity; qtyInput.placeholder = 'e.g. 2';
    const qtyWarn = this._el('div', 'color:#92400e;background:#fef3c7;border:1px solid #f59e0b;border-radius:6px;padding:6px 10px;font-size:12px;margin-top:4px;display:none');
    qtyWarn.textContent = '⚠ High quantity — verify with doctor';
    const qtyErr = this._errEl();
    qtyInput.addEventListener('input', () => {
      state.quantity = qtyInput.value;
      const q = parseFloat(state.quantity);
      qtyWarn.style.display = (q > WARN_QTY && q <= MAX_QTY) ? 'block' : 'none';
    });
    qtySection.append(qtyLbl, qtyInput, qtyWarn, qtyErr);

    // ── dosage amount + unit section ────────────────────────────────────────
    const doseSection = this._el('div', 'gap:8px;margin-bottom:10px;align-items:flex-start');
    const amtCol   = this._el('div', 'flex:2');
    const amtLbl   = this._el('label', 'font-size:13px;font-weight:600;margin-bottom:4px;display:block');
    amtLbl.textContent = 'Amount';
    const amtInput = this._el('input', '');
    amtInput.type = 'number'; amtInput.min = '0'; amtInput.className = 'input';
    amtInput.value = state.amount; amtInput.placeholder = 'e.g. 500';
    const amtErr = this._errEl();
    amtInput.addEventListener('input', () => { state.amount = amtInput.value; });
    amtCol.append(amtLbl, amtInput, amtErr);

    const unitCol = this._el('div', 'flex:1');
    const unitLbl = this._el('label', 'font-size:13px;font-weight:600;margin-bottom:4px;display:block');
    unitLbl.textContent = 'Unit';
    const unitSel = this._el('select', '');
    unitSel.setAttribute('aria-label', 'Dosage unit');
    unitSel.className = 'input';
    this._syncUnitSel(unitSel, state.route, state.unit);
    unitSel.addEventListener('change', () => { state.unit = unitSel.value; });
    unitCol.append(unitLbl, unitSel);
    doseSection.append(amtCol, unitCol);

    card.append(qtySection, doseSection);

    // ── frequency ───────────────────────────────────────────────────────────
    const freqGroup = this._el('div', 'margin-bottom:10px');
    const freqLbl   = this._el('label', 'font-size:13px;font-weight:600;margin-bottom:6px;display:block');
    freqLbl.textContent = 'Frequency';
    const freqToggle = this._el('div', 'display:flex;gap:6px;margin-bottom:10px');
    const freqErr    = this._errEl();

    const mealsSection = this._el('div', '');
    MB_MEALS.forEach((label, i) => {
      const mkey = MB_MEAL_KEYS[i];
      const row  = this._el('label', 'display:flex;align-items:center;gap:8px;font-size:14px;padding:4px 0;cursor:pointer');
      const cb   = document.createElement('input');
      cb.type = 'checkbox'; cb.style.accentColor = 'var(--primary)';
      cb.checked = state.meals.includes(mkey);
      cb.addEventListener('change', () => {
        if (cb.checked) { if (!state.meals.includes(mkey)) state.meals.push(mkey); }
        else { state.meals = state.meals.filter(k => k !== mkey); }
        if (state.meals.length) freqErr.style.display = 'none';
      });
      row.append(cb, document.createTextNode(' ' + label));
      mealsSection.appendChild(row);
    });

    const intSection  = this._el('div', 'align-items:center;gap:10px');
    const intInput    = this._el('input', '');
    intInput.type = 'number'; intInput.min = '1'; intInput.max = '24';
    intInput.className = 'input'; intInput.style.width = '80px';
    intInput.value = state.intervalHours;
    intInput.addEventListener('input', () => { state.intervalHours = intInput.value; });
    const intErr = this._errEl();
    intSection.append(this._text('Every '), intInput, this._text(' hours'), intErr);

    const dailySection = this._el('div', 'align-items:center;gap:10px');
    const dailyInput   = this._el('input', '');
    dailyInput.type = 'number'; dailyInput.min = '1'; dailyInput.max = '12';
    dailyInput.className = 'input'; dailyInput.style.width = '80px';
    dailyInput.value = state.dailyTimes;
    dailyInput.addEventListener('input', () => { state.dailyTimes = dailyInput.value; });
    const dailyErr = this._errEl();
    dailySection.append(this._text('Take '), dailyInput, this._text(' times a day'), dailyErr);

    const syncFreq = () => {
      mealsSection.style.display = state.freqType === 'meals'    ? 'block' : 'none';
      intSection.style.display   = state.freqType === 'interval' ? 'flex'  : 'none';
      dailySection.style.display = state.freqType === 'daily'    ? 'flex'  : 'none';
      [mealsBtn, intBtn, dailyBtn].forEach((b, i) => {
        b.className = 'btn btn-sm ' + (['meals','interval','daily'][i] === state.freqType ? 'btn-primary' : 'btn-outline');
      });
    };

    const mealsBtn = this._btn('Meals',    () => { state.freqType = 'meals';    syncFreq(); });
    const intBtn   = this._btn('Interval', () => { state.freqType = 'interval'; syncFreq(); });
    const dailyBtn = this._btn('Daily',    () => { state.freqType = 'daily';    syncFreq(); });
    freqToggle.append(mealsBtn, intBtn, dailyBtn);
    freqGroup.append(freqLbl, freqToggle, freqErr, mealsSection, intSection, dailySection);
    card.appendChild(freqGroup);
    syncFreq();

    // ── duration ─────────────────────────────────────────────────────────────
    const durGroup = this._el('div', '');
    const durLbl   = this._el('label', 'font-size:13px;font-weight:600;margin-bottom:6px;display:block');
    durLbl.textContent = 'Duration';
    const durSel = this._el('select', '');
    durSel.setAttribute('aria-label', 'Treatment duration');
    durSel.className = 'input'; durSel.style.marginBottom = '8px';
    [['ongoing','Ongoing / Chronic'],['days','For a number of days'],['untilDate','Until a specific date']].forEach(([v, t]) => {
      const opt = document.createElement('option');
      opt.value = v; opt.textContent = t;
      if (v === state.durationType) opt.selected = true;
      durSel.appendChild(opt);
    });

    const daysSection = this._el('div', 'align-items:center;gap:10px');
    const daysInput   = this._el('input', '');
    daysInput.type = 'number'; daysInput.min = '1'; daysInput.max = '730';
    daysInput.className = 'input'; daysInput.style.width = '100px';
    daysInput.value = state.durationDays;
    daysInput.addEventListener('input', () => { state.durationDays = daysInput.value; });
    const daysErr = this._errEl();
    daysSection.append(this._text('For '), daysInput, this._text(' days'), daysErr);

    const dateSection = this._el('div', 'align-items:center;gap:10px');
    const dateInput   = this._el('input', '');
    dateInput.type = 'date'; dateInput.className = 'input'; dateInput.style.width = '180px';
    dateInput.value = state.durationDate;
    dateInput.min   = new Date().toISOString().split('T')[0];
    dateInput.addEventListener('change', () => { state.durationDate = dateInput.value; });
    const dateErr = this._errEl();
    dateSection.append(this._text('End date: '), dateInput, dateErr);

    const syncDur = () => {
      daysSection.style.display = state.durationType === 'days'      ? 'flex' : 'none';
      dateSection.style.display = state.durationType === 'untilDate' ? 'flex' : 'none';
    };
    durSel.addEventListener('change', () => { state.durationType = durSel.value; syncDur(); });
    durGroup.append(durLbl, durSel, daysSection, dateSection);
    card.appendChild(durGroup);
    syncDur();

    // ── price + instructions ─────────────────────────────────────────────────
    const piRow = this._el('div', 'display:flex;gap:8px;margin-top:10px;align-items:flex-start');

    const priceCol = this._el('div', 'flex:1');
    const priceLbl = this._el('label', 'font-size:13px;font-weight:600;margin-bottom:4px;display:block');
    priceLbl.textContent = 'Price *';
    const priceWrap = this._el('div', 'position:relative;display:flex;align-items:center');
    const priceSign = this._el('span', 'position:absolute;left:10px;font-size:14px;color:var(--text-secondary);pointer-events:none;font-variant-numeric:tabular-nums');
    priceSign.textContent = '$';
    const priceInput = this._el('input', '');
    priceInput.type = 'number'; priceInput.min = '0'; priceInput.step = '0.01';
    priceInput.className = 'input';
    priceInput.style.cssText = 'padding-left:22px;font-variant-numeric:tabular-nums';
    priceInput.value = state.price; priceInput.placeholder = '0.00';
    priceInput.setAttribute('aria-label', 'Medication price');
    priceInput.required = true;
    const priceErr = this._errEl();
    priceInput.addEventListener('input', () => {
      state.price = priceInput.value;
      if (parseFloat(state.price) > 0) priceErr.style.display = 'none';
    });
    priceWrap.append(priceSign, priceInput);
    priceCol.append(priceLbl, priceWrap, priceErr);

    const instrCol = this._el('div', 'flex:2');
    const instrLbl = this._el('label', 'font-size:13px;font-weight:600;margin-bottom:4px;display:block');
    instrLbl.textContent = 'Instructions';
    const instrInput = this._el('input', '');
    instrInput.type = 'text'; instrInput.className = 'input';
    instrInput.value = state.instructions; instrInput.placeholder = 'e.g. Take with food';
    instrInput.setAttribute('aria-label', 'Medication instructions (optional)');
    instrInput.addEventListener('input', () => { state.instructions = instrInput.value; });
    instrCol.append(instrLbl, instrInput);

    piRow.append(priceCol, instrCol);
    card.appendChild(piRow);

    // ── initial dosage sync ──────────────────────────────────────────────────
    this._syncDosage(state, qtySection, doseSection, qtyBtn, doseBtn);

    // Store error elements on the card for _showErrors / _validate access
    card._errName  = nameErr;
    card._errQty   = qtyErr;
    card._errAmt   = amtErr;
    card._errFreq  = freqErr;
    card._errInt   = intErr;
    card._errDaily = dailyErr;
    card._errDays  = daysErr;
    card._errDate  = dateErr;
    card._errPrice = priceErr;

    return card;
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  _el(tag, style) {
    const el = document.createElement(tag);
    if (style) el.style.cssText = style;
    return el;
  }

  _text(t) {
    const s = document.createElement('span');
    s.style.fontSize = '14px'; s.textContent = t;
    return s;
  }

  _errEl() {
    const el = this._el('div', 'color:var(--danger);font-size:12px;margin-top:2px;display:none');
    return el;
  }

  _btn(label, onClick) {
    const b = document.createElement('button');
    b.type = 'button'; b.className = 'btn btn-sm btn-outline';
    b.textContent = label;
    b.addEventListener('click', onClick);
    return b;
  }

  _syncDosage(state, qtySection, doseSection, qtyBtn, doseBtn) {
    const isQty = state.dosageType === 'quantity';
    qtySection.style.display  = isQty ? 'block' : 'none';
    doseSection.style.display = isQty ? 'none'  : 'flex';
    qtyBtn.className  = 'btn btn-sm ' + (isQty  ? 'btn-primary' : 'btn-outline');
    doseBtn.className = 'btn btn-sm ' + (!isQty ? 'btn-primary' : 'btn-outline');
  }

  _syncUnitSel(sel, route, currentUnit) {
    const units = MB_ROUTE_UNITS[route] || ['mg'];
    sel.innerHTML = '';
    units.forEach(u => {
      const opt = document.createElement('option');
      opt.value = u; opt.textContent = u;
      if (u === currentUnit) opt.selected = true;
      sel.appendChild(opt);
    });
  }

  _autocomplete(input, box, onSelect) {
    clearTimeout(input._mbTimer);
    const q = input.value.trim();
    if (q.length < 2) { box.style.display = 'none'; return; }
    input._mbTimer = setTimeout(async () => {
      try {
        const res = await api.get(`/medications/search?q=${encodeURIComponent(q)}&limit=8`);
        const results = res.results || [];
        if (!results.length) { box.style.display = 'none'; return; }
        box.innerHTML = '';
        results.forEach(r => {
          const item = document.createElement('div');
          item.style.cssText = 'padding:8px 12px;cursor:pointer;font-size:14px;border-bottom:1px solid var(--border)';
          item.textContent = '💊 ' + r;
          item.addEventListener('mousedown', e => e.preventDefault());
          item.addEventListener('click', () => onSelect(r));
          item.addEventListener('mouseover', () => { item.style.background = 'var(--surface-raised)'; });
          item.addEventListener('mouseout',  () => { item.style.background = ''; });
          box.appendChild(item);
        });
        box.style.display = 'block';
      } catch (_) { box.style.display = 'none'; }
    }, 300);
  }

  // ── Validation ────────────────────────────────────────────────────────────

  _validate(state) {
    const e = {};
    if (!state.name.trim())           e.name = 'Medication name required';
    if (state.dosageType === 'quantity') {
      const q = parseFloat(state.quantity);
      if (!q || q <= 0)              e.quantity = 'Enter a valid quantity';
      else if (q > MAX_QTY)          e.quantity = `Quantity exceeds safe limit (${MAX_QTY})`;
    } else {
      const a = parseFloat(state.amount);
      if (!a || a <= 0)              e.amount = 'Enter a valid amount';
    }
    if (state.freqType === 'meals' && !state.meals.length) e.freq = 'Select at least one meal';
    if (state.freqType === 'interval') {
      const h = parseInt(state.intervalHours);
      if (!h || h < 1)              e.interval = 'Minimum 1 hour';
      else if (h > 24)              e.interval = 'Maximum 24 hours';
    }
    if (state.freqType === 'daily') {
      const t = parseInt(state.dailyTimes);
      if (!t || t < 1)              e.daily = 'Minimum 1 time per day';
      else if (t > 12)              e.daily = 'Maximum 12 times per day';
    }
    if (state.durationType === 'days') {
      const d = parseInt(state.durationDays);
      if (!d || d < 1)              e.days = 'Enter number of days';
      else if (d > 730)             e.days = 'Maximum 730 days';
    }
    if (state.durationType === 'untilDate') {
      if (!state.durationDate)      e.date = 'Select a date';
      else if (new Date(state.durationDate) <= new Date()) e.date = 'Date must be in the future';
    }
    if (state.price === '' || state.price == null) e.price = 'Price required';
    else {
      const p = parseFloat(state.price);
      if (isNaN(p) || p < 0)        e.price = 'Enter a valid price';
    }
    return e;
  }

  _showErrors(card, errors) {
    const set = (el, msg) => { if (!el) return; el.textContent = msg || ''; el.style.display = msg ? 'block' : 'none'; };
    set(card._errName,  errors.name);
    set(card._errQty,   errors.quantity);
    set(card._errAmt,   errors.amount);
    set(card._errFreq,  errors.freq);
    set(card._errInt,   errors.interval);
    set(card._errDaily, errors.daily);
    set(card._errDays,  errors.days);
    set(card._errDate,  errors.date);
    set(card._errPrice, errors.price);
  }

  // ── Payload ───────────────────────────────────────────────────────────────

  _buildPayload(state) {
    const dosage = state.dosageType === 'quantity'
      ? `${state.quantity} ${state.route}`
      : `${state.amount} ${state.unit}`;
    const frequency = state.freqType === 'meals'
      ? state.meals.map(k => MB_MEALS[MB_MEAL_KEYS.indexOf(k)]).join(', ')
      : state.freqType === 'interval' ? `Every ${state.intervalHours}h` : `${state.dailyTimes}x daily`;
    return {
      name: state.name.trim(), dosage, frequency,
      route:          state.route,
      dosage_type:    state.dosageType,
      quantity:       state.dosageType === 'quantity' ? parseFloat(state.quantity) : null,
      dosage_amount:  state.dosageType === 'dosage'   ? parseFloat(state.amount)   : null,
      dosage_unit:    state.dosageType === 'dosage'   ? state.unit                 : null,
      frequency_type: state.freqType,
      meals:          state.freqType === 'meals'    ? [...state.meals]              : null,
      interval_hours: state.freqType === 'interval' ? parseInt(state.intervalHours) : null,
      daily_times:    state.freqType === 'daily'    ? parseInt(state.dailyTimes)    : null,
      duration_type:  state.durationType,
      duration_days:  state.durationType === 'days'      ? parseInt(state.durationDays) : null,
      duration_date:  state.durationType === 'untilDate' ? state.durationDate            : null,
      price:          parseFloat(state.price) || 0,
      instructions:   (state.instructions || '').trim(),
    };
  }
}
