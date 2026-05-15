const API_BASE = '/api';

class ApiClient {
  constructor() {
    this.token = localStorage.getItem('access_token');
    this.refreshToken = localStorage.getItem('refresh_token');
    this._refreshPromise = null;
  }

  async request(method, path, data = null) {
    const opts = {
      method,
      headers: { 'Content-Type': 'application/json' },
    };
    if (this.token) opts.headers['Authorization'] = `Bearer ${this.token}`;
    if (data) opts.body = JSON.stringify(data);

    let res = await fetch(`${API_BASE}${path}`, opts);

    // Auto-refresh on 401 — singleton promise prevents concurrent refresh race
    if (res.status === 401 && this.refreshToken) {
      if (!this._refreshPromise) {
        this._refreshPromise = (async () => {
          try {
            const r = await fetch(`${API_BASE}/auth/refresh`, {
              method: 'POST', headers: { 'Content-Type': 'application/json' },
              body: JSON.stringify({ refreshToken: this.refreshToken }),
            });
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
        res = await fetch(`${API_BASE}${path}`, opts);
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

  get(path) { return this.request('GET', path); }
  post(path, data) { return this.request('POST', path, data); }
  put(path, data) { return this.request('PUT', path, data); }
  del(path) { return this.request('DELETE', path); }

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
