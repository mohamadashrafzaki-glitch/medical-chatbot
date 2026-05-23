(function () {
  const CONSENT_KEY = 'medime-cookie-consent';
  const THEME_KEY = 'medime-theme';

  function hasConsent() {
    return localStorage.getItem(CONSENT_KEY) !== null;
  }

  function acceptAll() {
    localStorage.setItem(CONSENT_KEY, JSON.stringify({ essential: true, preferences: true, savedAt: Date.now() }));
    removeBanner();
  }

  function rejectOptional() {
    localStorage.setItem(CONSENT_KEY, JSON.stringify({ essential: true, preferences: false, savedAt: Date.now() }));
    localStorage.removeItem(THEME_KEY);
    removeBanner();
  }

  function removeBanner() {
    const banner = document.getElementById('cookie-banner');
    if (banner) banner.remove();
  }

  function showBanner() {
    const banner = document.createElement('div');
    banner.id = 'cookie-banner';
    banner.setAttribute('role', 'dialog');
    banner.setAttribute('aria-label', 'Cookie consent');
    banner.style.cssText = [
      'position:fixed', 'bottom:0', 'left:0', 'right:0', 'z-index:9999',
      'background:#111827', 'color:#f9fafb', 'padding:16px 24px',
      'display:flex', 'align-items:center', 'justify-content:space-between',
      'flex-wrap:wrap', 'gap:12px', 'font-family:inherit', 'font-size:14px',
      'border-top:1px solid #374151',
    ].join(';');

    const text = document.createElement('p');
    text.style.cssText = 'margin:0;flex:1;min-width:200px;line-height:1.5;';
    text.innerHTML = 'We use essential cookies for authentication and optional storage for your theme preference. '
      + '<a href="/cookies.html" style="color:#2dd4bf;text-decoration:underline;">Cookie Policy</a>';

    const btnGroup = document.createElement('div');
    btnGroup.style.cssText = 'display:flex;gap:8px;flex-shrink:0;';

    const btnReject = document.createElement('button');
    btnReject.textContent = 'Essential only';
    btnReject.style.cssText = 'padding:8px 16px;background:transparent;border:1px solid #4b5563;'
      + 'color:#d1d5db;border-radius:4px;cursor:pointer;font-family:inherit;font-size:13px;font-weight:500;';
    btnReject.addEventListener('click', rejectOptional);

    const btnAccept = document.createElement('button');
    btnAccept.textContent = 'Accept all';
    btnAccept.style.cssText = 'padding:8px 16px;background:#0d9488;border:none;'
      + 'color:#fff;border-radius:4px;cursor:pointer;font-family:inherit;font-size:13px;font-weight:600;';
    btnAccept.addEventListener('click', acceptAll);

    btnGroup.appendChild(btnReject);
    btnGroup.appendChild(btnAccept);
    banner.appendChild(text);
    banner.appendChild(btnGroup);
    document.body.appendChild(banner);
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', function () {
      if (!hasConsent()) showBanner();
    });
  } else {
    if (!hasConsent()) showBanner();
  }
})();
