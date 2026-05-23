(function () {
  var KEY = 'medime-cookie-consent';
  if (localStorage.getItem(KEY)) return;

  var banner = document.createElement('div');
  banner.id = 'cookie-consent-banner';
  banner.setAttribute('role', 'region');
  banner.setAttribute('aria-label', 'Cookie consent');
  banner.style.cssText = [
    'position:fixed',
    'bottom:0',
    'left:0',
    'right:0',
    'z-index:9999',
    'background:var(--surface,#fff)',
    'border-top:1px solid var(--border,#e2e8f0)',
    'padding:16px 24px',
    'display:flex',
    'align-items:center',
    'gap:16px',
    'flex-wrap:wrap',
    'box-shadow:0 -4px 16px rgba(0,0,0,0.08)'
  ].join(';');

  var msg = document.createElement('p');
  msg.style.cssText = 'margin:0;flex:1;font-size:14px;color:var(--text,#111827);line-height:1.5';
  msg.innerHTML = "We use essential cookies to keep you signed in and remember your preferences. <a href='/cookies.html' style='color:#00C9A7'>Cookie Policy</a>";

  var btnWrap = document.createElement('div');
  btnWrap.style.cssText = 'display:flex;gap:8px;flex-shrink:0';

  var acceptBtn = document.createElement('button');
  acceptBtn.type = 'button';
  acceptBtn.textContent = 'Accept All';
  acceptBtn.style.cssText = 'background:#00C9A7;color:#fff;border:none;padding:8px 20px;border-radius:8px;cursor:pointer;font-weight:600;font-size:14px';

  var rejectBtn = document.createElement('button');
  rejectBtn.type = 'button';
  rejectBtn.textContent = 'Reject Non-Essential';
  rejectBtn.style.cssText = 'background:transparent;color:var(--text-secondary,#374151);border:1px solid var(--border,#e2e8f0);padding:8px 20px;border-radius:8px;cursor:pointer;font-size:14px';

  function dismiss(choice) {
    localStorage.setItem(KEY, choice);
    banner.style.display = 'none';
  }

  acceptBtn.addEventListener('click', function () { dismiss('accepted'); });
  rejectBtn.addEventListener('click', function () { dismiss('rejected'); });

  btnWrap.appendChild(acceptBtn);
  btnWrap.appendChild(rejectBtn);
  banner.appendChild(msg);
  banner.appendChild(btnWrap);

  if (document.body) {
    document.body.appendChild(banner);
  } else {
    document.addEventListener('DOMContentLoaded', function () {
      document.body.appendChild(banner);
    });
  }
})();
