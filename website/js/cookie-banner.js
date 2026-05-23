(function () {
  var CONSENT_KEY = 'medime-consent';

  function getConsent() { return localStorage.getItem(CONSENT_KEY); }
  function setConsent(val) { localStorage.setItem(CONSENT_KEY, val); }

  function removeBanner() {
    var b = document.getElementById('medime-cookie-banner');
    if (b) b.parentNode.removeChild(b);
  }

  function enforceThemeGate() {
    if (getConsent() === 'rejected') {
      localStorage.removeItem('medime-theme');
      document.documentElement.removeAttribute('data-theme');
    }
  }

  function accept() {
    setConsent('accepted');
    removeBanner();
  }

  function reject() {
    setConsent('rejected');
    removeBanner();
    localStorage.removeItem('medime-theme');
    document.documentElement.removeAttribute('data-theme');
  }

  function injectBanner() {
    if (document.getElementById('medime-cookie-banner')) return;
    var banner = document.createElement('div');
    banner.id = 'medime-cookie-banner';
    banner.setAttribute('role', 'dialog');
    banner.setAttribute('aria-modal', 'false');
    banner.setAttribute('aria-label', 'Cookie consent');
    banner.style.cssText = [
      'position:fixed;bottom:0;left:0;right:0;z-index:9999',
      'background:var(--surface,#ffffff)',
      'border-top:1px solid var(--border,#e2e8f0)',
      'padding:16px 24px',
      'display:flex;align-items:center;gap:16px;flex-wrap:wrap',
      'justify-content:space-between',
      'font-family:-apple-system,BlinkMacSystemFont,"Segoe UI",system-ui,sans-serif',
      'font-size:14px;color:var(--text,#111827)',
      'box-shadow:0 -4px 16px rgba(0,0,0,.08)',
    ].join(';');
    banner.innerHTML =
      '<span style="flex:1;min-width:200px;line-height:1.5">' +
        'MediMe uses cookies to improve your experience. ' +
        '<a href="/cookies.html" style="color:var(--primary,#00C9A7);text-decoration:underline;">Learn more</a>.' +
      '</span>' +
      '<div style="display:flex;gap:8px;flex-shrink:0">' +
        '<button id="medime-cookie-reject" style="' +
          'padding:8px 20px;border-radius:6px;font-size:13px;font-weight:600;cursor:pointer;' +
          'background:transparent;border:1px solid var(--border,#e2e8f0);' +
          'color:var(--text-secondary,#374151);font-family:inherit' +
        '">Reject</button>' +
        '<button id="medime-cookie-accept" style="' +
          'padding:8px 20px;border-radius:6px;font-size:13px;font-weight:600;cursor:pointer;' +
          'background:var(--primary,#00C9A7);border:1px solid transparent;' +
          'color:#fff;font-family:inherit' +
        '">Accept</button>' +
      '</div>';
    document.body.appendChild(banner);
    document.getElementById('medime-cookie-accept').addEventListener('click', accept);
    document.getElementById('medime-cookie-reject').addEventListener('click', reject);
  }

  if (!getConsent()) {
    if (document.readyState === 'loading') {
      document.addEventListener('DOMContentLoaded', injectBanner);
    } else {
      injectBanner();
    }
  } else {
    enforceThemeGate();
  }
}());
