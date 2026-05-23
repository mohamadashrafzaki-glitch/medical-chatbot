/* MediMe cookie consent banner — GDPR opt-in/out with localStorage gate */
(function () {
  var CONSENT_KEY = 'medime-consent';
  var THEME_KEY   = 'medime-theme';

  function getConsent() { return localStorage.getItem(CONSENT_KEY); }

  /* Gate non-essential localStorage writes so rejection persists across sessions */
  var _origSetItem = Storage.prototype.setItem;
  Storage.prototype.setItem = function (key, value) {
    if (key === THEME_KEY && getConsent() === 'rejected') return;
    _origSetItem.call(this, key, value);
  };

  /* If previously rejected, clear any residual theme preference */
  if (getConsent() === 'rejected') {
    try { localStorage.removeItem(THEME_KEY); } catch (e) { /* ignore */ }
  }

  function removeBanner() {
    var el = document.getElementById('_mcb');
    if (el) el.parentNode.removeChild(el);
  }

  function accept() {
    try { localStorage.setItem(CONSENT_KEY, 'accepted'); } catch (e) { /* ignore */ }
    removeBanner();
  }

  function reject() {
    try {
      localStorage.setItem(CONSENT_KEY, 'rejected');
      localStorage.removeItem(THEME_KEY);
    } catch (e) { /* ignore */ }
    removeBanner();
  }

  function showBanner() {
    var isDark = document.documentElement.getAttribute('data-theme') === 'dark';
    var bg     = isDark ? '#1f2937' : '#ffffff';
    var text   = isDark ? '#f1f5f9' : '#111827';
    var border = isDark ? '#374151' : '#e2e8f0';

    var banner = document.createElement('div');
    banner.id = '_mcb';
    banner.setAttribute('role', 'dialog');
    banner.setAttribute('aria-label', 'Cookie consent');
    banner.style.cssText = [
      'position:fixed', 'bottom:0', 'left:0', 'right:0',
      'background:' + bg, 'color:' + text,
      'border-top:1px solid ' + border,
      'padding:14px 24px', 'display:flex', 'align-items:center',
      'justify-content:space-between', 'gap:16px', 'flex-wrap:wrap',
      'font-family:-apple-system,BlinkMacSystemFont,"Segoe UI",system-ui,sans-serif',
      'font-size:13px', 'line-height:1.5', 'z-index:9999',
      'box-shadow:0 -2px 12px rgba(0,0,0,.08)'
    ].join(';');

    var msg = document.createElement('p');
    msg.style.cssText = 'margin:0;flex:1;min-width:200px';
    msg.innerHTML = 'We use functional localStorage to remember your theme preference and session. '
      + 'See our <a href="/privacy.html" style="color:#0d9488;text-decoration:underline">Privacy Policy</a> '
      + 'and <a href="/cookies.html" style="color:#0d9488;text-decoration:underline">Cookies Policy</a>.';

    var btnWrap = document.createElement('div');
    btnWrap.style.cssText = 'display:flex;gap:8px;flex-shrink:0';

    var btnReject = document.createElement('button');
    btnReject.textContent = 'Reject';
    btnReject.style.cssText = [
      'padding:7px 16px', 'border-radius:6px', 'border:1px solid ' + border,
      'background:transparent', 'color:' + text, 'font-size:13px',
      'font-weight:500', 'cursor:pointer', 'font-family:inherit'
    ].join(';');
    btnReject.onclick = reject;

    var btnAccept = document.createElement('button');
    btnAccept.textContent = 'Accept';
    btnAccept.style.cssText = [
      'padding:7px 16px', 'border-radius:6px', 'border:1px solid #0d9488',
      'background:#0d9488', 'color:#ffffff', 'font-size:13px',
      'font-weight:500', 'cursor:pointer', 'font-family:inherit'
    ].join(';');
    btnAccept.onclick = accept;

    btnWrap.appendChild(btnReject);
    btnWrap.appendChild(btnAccept);
    banner.appendChild(msg);
    banner.appendChild(btnWrap);
    document.body.appendChild(banner);
  }

  document.addEventListener('DOMContentLoaded', function () {
    if (getConsent() === null) showBanner();
  });

  window.MediMeConsent = { accept: accept, reject: reject, getConsent: getConsent };
}());
