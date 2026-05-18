const API_BASE = '/api';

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
      if (fetchErr.name === 'AbortError') throw new Error('Request timed out. Check your connection and try again.');
      throw new Error('Cannot reach the server. Check your connection.');
    }

    // Auto-refresh on 401 — singleton promise prevents concurrent refresh race
    if (res.status === 401 && this.refreshToken) {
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
      const refreshed = await this._refreshPromise;
      if (refreshed) {
        opts.headers['Authorization'] = `Bearer ${this.token}`;
        try {
          const ctrl3 = new AbortController();
          const tid3 = setTimeout(() => ctrl3.abort(), 12_000);
          res = await fetch(`${API_BASE}${path}`, { ...opts, signal: ctrl3.signal });
          clearTimeout(tid3);
        } catch (retryErr) {
          if (retryErr.name === 'AbortError') throw new Error('Request timed out. Check your connection and try again.');
          throw new Error('Cannot reach the server. Check your connection.');
        }
      } else {
        return null;
      }
    }
    if (!res.ok) {
      const err = await res.json().catch(() => ({ error: 'Request failed' }));
      throw new Error(err.error || 'Request failed');
    }
    return res.json();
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
  return new Date(d).toLocaleDateString('en-US', { year: 'numeric', month: 'short', day: 'numeric' });
}

// Format time — accepts "HH:MM:SS" or "HH:MM"
function formatTime(t) {
  if (!t) return '—';
  const [h, m] = t.split(':').map(Number);
  const ampm = h >= 12 ? 'PM' : 'AM';
  return `${((h % 12) || 12)}:${String(m).padStart(2, '0')} ${ampm}`;
}
