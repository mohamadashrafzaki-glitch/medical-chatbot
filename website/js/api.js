const API_BASE = '/api';

function htmlEscape(str){if(str==null)return'';return String(str).replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;').replace(/"/g,'&quot;').replace(/'/g,'&#x27;');}
window.htmlEscape=htmlEscape; window.esc=htmlEscape;

function showNetworkErrorModal(message, retryFn) {
  document.getElementById('_net-err')?.remove();
  const el = document.createElement('div');
  el.id = '_net-err';
  el.style.cssText = 'position:fixed;inset:0;z-index:9999;background:rgba(0,0,0,.72);display:flex;align-items:center;justify-content:center;';
  el.innerHTML = `<div style="background:#111827;color:#f9fafb;border-radius:14px;padding:36px 28px;max-width:400px;width:90%;text-align:center;box-shadow:0 24px 64px rgba(0,0,0,.6)">
    <div style="font-size:36px;margin-bottom:12px">⚠️</div>
    <h3 style="font-size:18px;font-weight:700;margin-bottom:10px;color:#f9fafb">Connection Error</h3>
    <p style="font-size:14px;color:#d1d5db;margin-bottom:26px;line-height:1.5">${message}</p>
    <button id="_net-retry" style="background:#0d9488;color:#fff;border:none;border-radius:8px;padding:11px 28px;font-size:14px;font-weight:600;cursor:pointer">Retry</button>
    <button id="_net-dismiss" style="background:transparent;color:#9ca3af;border:none;padding:11px 16px;font-size:14px;cursor:pointer;margin-left:8px">Dismiss</button>
  </div>`;
  document.body.appendChild(el);
  el.querySelector('#_net-retry').onclick = () => { el.remove(); retryFn?.(); };
  el.querySelector('#_net-dismiss').onclick = () => el.remove();
}

class ApiClient {
  constructor() {
    this.token = localStorage.getItem('access_token');
    this.refreshToken = localStorage.getItem('refresh_token');
    this._refreshPromise = null;
    this._cache = new Map();          // path → { data, ts }
    this._ttl   = 60_000;            // 60 s TTL for GET responses
  }

  async request(method, path, data = null) {
    const opts = {
      method,
      headers: { 'Content-Type': 'application/json' },
    };
    if (this.token) opts.headers['Authorization'] = `Bearer ${this.token}`;
    if (data) opts.body = JSON.stringify(data);

    let res;
    try {
      const ctrl = new AbortController();
      const tid = setTimeout(() => ctrl.abort(), 12_000);
      res = await fetch(`${API_BASE}${path}`, { ...opts, signal: ctrl.signal });
      clearTimeout(tid);
    } catch (fetchErr) {
      const msg = fetchErr.name === 'AbortError' ? 'Request timed out. Check your connection and try again.' : 'Cannot reach the server. Check your connection.';
      showNetworkErrorModal(msg, () => this.request(method, path, data));
      throw new Error(msg);
    }

    // Auto-refresh on 401 — singleton promise prevents concurrent refresh race
    if (res.status === 401 && this.refreshToken) {
      const refreshed = await this.ensureFreshToken();
      if (refreshed) {
        opts.headers['Authorization'] = `Bearer ${this.token}`;
        try {
          const ctrl3 = new AbortController();
          const tid3 = setTimeout(() => ctrl3.abort(), 12_000);
          res = await fetch(`${API_BASE}${path}`, { ...opts, signal: ctrl3.signal });
          clearTimeout(tid3);
        } catch (retryErr) {
          const msg = retryErr.name === 'AbortError' ? 'Request timed out. Check your connection and try again.' : 'Cannot reach the server. Check your connection.';
          showNetworkErrorModal(msg, () => this.request(method, path, data));
          throw new Error(msg);
        }
      } else {
        return null;
      }
    }
    if (!res.ok) {
      const err = await res.json().catch(() => ({ error: 'Request failed' }));
      const msg = err.error || 'Request failed';
      if (res.status >= 500) showNetworkErrorModal(res.status === 502 ? 'The server is temporarily unavailable. Please try again shortly.' : msg, () => location.reload());
      throw new Error(msg);
    }
    return res.json();
  }

  // Refresh the access token via the shared singleton promise — same path the
  // 401 auto-refresh in request() uses. Public so raw fetch() callers
  // (multipart uploads) can retry once after a 401. Resolves true on success.
  ensureFreshToken() {
    if (!this.refreshToken) return Promise.resolve(false);
    if (!this._refreshPromise) {
      this._refreshPromise = (async () => {
        try {
          const ctrl2 = new AbortController();
          const tid2 = setTimeout(() => ctrl2.abort(), 12_000);
          const r = await fetch(`${API_BASE}/auth/refresh`, {
            signal: ctrl2.signal,
            method: 'POST', headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({ refreshToken: this.refreshToken }),
          });
          clearTimeout(tid2);
          if (r.ok) {
            const tokens = await r.json();
            this.token = tokens.accessToken;
            this.refreshToken = tokens.refreshToken;
            localStorage.setItem('access_token', this.token);
            localStorage.setItem('refresh_token', this.refreshToken);
            return true;
          }
          this.logout();
          return false;
        } finally {
          this._refreshPromise = null;
        }
      })();
    }
    return this._refreshPromise;
  }

  get(path, { bust = false } = {}) {
    if (!bust) {
      const hit = this._cache.get(path);
      if (hit && Date.now() - hit.ts < this._ttl) return Promise.resolve(hit.data);
    }
    return this.request('GET', path).then(data => {
      if (data !== null && data !== undefined) this._cache.set(path, { data, ts: Date.now() });
      return data;
    });
  }

  // Selective cache bust: clear any cached path that starts with prefix,
  // or clear everything when prefix is omitted.
  _bust(prefix) {
    if (prefix) { for (const k of this._cache.keys()) if (k.startsWith(prefix)) this._cache.delete(k); }
    else this._cache.clear();
  }

  post(path, data) { this._bust(); return this.request('POST', path, data); }
  put(path, data)  { this._bust(); return this.request('PUT',  path, data); }
  del(path)        { this._bust(); return this.request('DELETE', path); }

  async login(email, password) {
    const data = await this.post('/auth/login', { email, password });
    this.token = data.accessToken;
    this.refreshToken = data.refreshToken;
    localStorage.setItem('access_token', this.token);
    localStorage.setItem('refresh_token', this.refreshToken);
    localStorage.setItem('user', JSON.stringify(data.user));
    return data;
  }

  // Admin-only: provision a provider account. Backend fully provisions the user.
  // Resolves with { message, userId, email, role } on 201; rejects on 409/400 etc.
  adminCreateUser(payload) {
    return this.post('/admin/create-user', payload);
  }

  async register(formData) {
    const data = await this.post('/auth/register', formData);
    if (data.requiresEmailVerification) {
      return data;
    }
    this.token = data.accessToken;
    this.refreshToken = data.refreshToken;
    localStorage.setItem('access_token', this.token);
    localStorage.setItem('refresh_token', this.refreshToken);
    localStorage.setItem('user', JSON.stringify(data.user));
    return data;
  }

  logout() {
    this._bust();
    localStorage.removeItem('access_token');
    localStorage.removeItem('refresh_token');
    localStorage.removeItem('user');
    this.token = null;
    this.refreshToken = null;
    window.location.href = '/login';
  }

  getUser() {
    const u = localStorage.getItem('user');
    return u ? JSON.parse(u) : null;
  }

  isLoggedIn() { return !!this.token; }
  getToken()   { return this.token; }
}

const api = new ApiClient();

// Toast notification
function showToast(message, type = 'success') {
  const el = document.createElement('div');
  el.className = `toast toast-${type}`;
  el.textContent = message;
  document.body.appendChild(el);
  setTimeout(() => el.remove(), 3000);
}

// Format date
function formatDate(d) {
  if (!d) return '—';
  const [y, mo, day] = d.split('T')[0].split('-').map(Number);
  return new Date(y, mo - 1, day).toLocaleDateString('en-US', { year: 'numeric', month: 'short', day: 'numeric' });
}

// Format time — accepts "HH:MM:SS" or "HH:MM"
function formatTime(t) {
  if (!t) return '—';
  const [h, m] = t.split(':').map(Number);
  const ampm = h >= 12 ? 'PM' : 'AM';
  return `${((h % 12) || 12)}:${String(m).padStart(2, '0')} ${ampm}`;
}
