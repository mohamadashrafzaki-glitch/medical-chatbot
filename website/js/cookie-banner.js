/* MediMe cookie consent banner — GDPR opt-in/opt-out gate for localStorage */
(function () {
  var CONSENT_KEY = 'medime-cookie-consent';

  function getConsent() {
    try { return localStorage.getItem(CONSENT_KEY); } catch (e) { return null; }
  }

  function setConsent(value) {
    try { localStorage.setItem(CONSENT_KEY, value); } catch (e) {}
  }

  function isAccepted() { return getConsent() === 'accepted'; }

  window.CookieConsent = { isAccepted: isAccepted, getConsent: getConsent };

  if (getConsent() !== null) return;

  function show() {
    var banner = document.createElement('div');
    banner.id = 'cookie-banner';
    banner.setAttribute('role', 'dialog');
    banner.setAttribute('aria-modal', 'false');
    banner.setAttribute('aria-label', 'Cookie consent');
    banner.setAttribute('aria-live', 'polite');

    banner.style.cssText = [
      'position:fixed',
      'bottom:0',
      'left:0',
      'right:0',
      'z-index:9999',
      'padding:16px 24px',
      'display:flex',
      'align-items:center',
      'justify-content:space-between',
      'flex-wrap:wrap',
      'gap:12px',
      'background:var(--surface,#ffffff)',
      'border-top:1px solid var(--border,#e2e8f0)',
      'box-shadow:0 -2px 12px rgba(0,0,0,.08)',
      'font-family:inherit',
      'font-size:14px',
      'color:var(--text,#111827)',
      'line-height:1.5',
    ].join(';');

    var text = document.createElement('p');
    text.style.cssText = 'margin:0;flex:1;min-width:260px';
    text.innerHTML = 'We use localStorage to remember your theme preference.'
      + ' See our <a href="/cookies" style="color:var(--primary,#0d9488);text-decoration:underline">Cookie Policy</a>.';

    var actions = document.createElement('div');
    actions.style.cssText = 'display:flex;gap:8px;flex-shrink:0';

    var rejectBtn = document.createElement('button');
    rejectBtn.id = 'cookie-reject';
    rejectBtn.textContent = 'Reject';
    rejectBtn.setAttribute('aria-label', 'Reject non-essential cookies');
    rejectBtn.style.cssText = [
      'padding:8px 16px',
      'border:1px solid var(--border,#e2e8f0)',
      'border-radius:6px',
      'background:transparent',
      'color:var(--text-secondary,#374151)',
      'font-size:14px',
      'font-family:inherit',
      'cursor:pointer',
      'white-space:nowrap',
    ].join(';');

    var acceptBtn = document.createElement('button');
    acceptBtn.id = 'cookie-accept';
    acceptBtn.textContent = 'Accept';
    acceptBtn.setAttribute('aria-label', 'Accept cookies');
    acceptBtn.style.cssText = [
      'padding:8px 16px',
      'border:none',
      'border-radius:6px',
      'background:var(--primary,#0d9488)',
      'color:#ffffff',
      'font-size:14px',
      'font-family:inherit',
      'cursor:pointer',
      'white-space:nowrap',
    ].join(';');

    actions.appendChild(rejectBtn);
    actions.appendChild(acceptBtn);
    banner.appendChild(text);
    banner.appendChild(actions);
    document.body.appendChild(banner);

    acceptBtn.addEventListener('click', function () {
      setConsent('accepted');
      if (banner.parentNode) banner.parentNode.removeChild(banner);
      window.dispatchEvent(new CustomEvent('cookieConsentGranted'));
    });

    rejectBtn.addEventListener('click', function () {
      setConsent('rejected');
      if (banner.parentNode) banner.parentNode.removeChild(banner);
    });
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', show);
  } else {
    show();
  }
})();
