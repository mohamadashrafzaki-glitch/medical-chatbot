(function () {
  'use strict';

  var CONSENT_KEY = 'medime-consent';
  var THEME_KEY   = 'medime-theme';

  function getConsent() {
    try { return localStorage.getItem(CONSENT_KEY); } catch (e) { return null; }
  }

  function setConsent(value) {
    try { localStorage.setItem(CONSENT_KEY, value); } catch (e) {}
  }

  function applyTheme() {
    try {
      var theme = localStorage.getItem(THEME_KEY);
      if (theme === 'dark' || theme === 'light') {
        document.documentElement.setAttribute('data-theme', theme);
      }
    } catch (e) {}
  }

  function removeBanner(banner) {
    banner.style.opacity = '0';
    banner.style.transform = 'translateY(8px)';
    setTimeout(function () {
      if (banner.parentNode) banner.parentNode.removeChild(banner);
    }, 250);
  }

  function buildBanner() {
    var banner = document.createElement('div');
    banner.id = 'medime-cookie-banner';
    banner.setAttribute('role', 'dialog');
    banner.setAttribute('aria-label', 'Cookie consent');
    banner.setAttribute('aria-modal', 'false');

    var s = banner.style;
    s.position      = 'fixed';
    s.bottom        = '24px';
    s.left          = '50%';
    s.transform     = 'translateX(-50%) translateY(0)';
    s.zIndex        = '9999';
    s.background    = 'var(--surface, #161b22)';
    s.border        = '1px solid var(--border, #2d3748)';
    s.borderRadius  = '12px';
    s.padding       = '16px 20px';
    s.maxWidth      = '600px';
    s.width         = 'calc(100vw - 48px)';
    s.display       = 'flex';
    s.alignItems    = 'center';
    s.gap           = '16px';
    s.flexWrap      = 'wrap';
    s.boxShadow     = '0 8px 32px rgba(0,0,0,0.4)';
    s.transition    = 'opacity 0.25s ease, transform 0.25s ease';
    s.fontFamily    = "system-ui, -apple-system, sans-serif";

    banner.innerHTML =
      '<p style="flex:1;font-size:13px;color:var(--text-secondary,#94a3b8);margin:0;min-width:200px">' +
        'We use essential cookies for authentication and a preference cookie (<code>medime-theme</code>) to remember your dark/light mode choice. ' +
        'No tracking or advertising cookies. <a href="/cookies.html" style="color:var(--primary,#2dd4bf);text-decoration:underline">Learn more</a>.' +
      '</p>' +
      '<div style="display:flex;gap:8px;flex-shrink:0">' +
        '<button id="medime-cookie-reject" style="padding:8px 16px;border-radius:8px;border:1px solid var(--border,#2d3748);background:transparent;color:var(--text-secondary,#94a3b8);font-size:13px;cursor:pointer;transition:border-color 0.2s">Reject optional</button>' +
        '<button id="medime-cookie-accept" style="padding:8px 16px;border-radius:8px;border:none;background:var(--primary,#2dd4bf);color:#07090c;font-size:13px;font-weight:600;cursor:pointer">Accept all</button>' +
      '</div>';

    return banner;
  }

  function init() {
    var consent = getConsent();

    if (consent === 'accepted') {
      applyTheme();
      return;
    }

    if (consent === 'rejected') {
      return;
    }

    var banner = buildBanner();
    document.body.appendChild(banner);

    document.getElementById('medime-cookie-accept').addEventListener('click', function () {
      setConsent('accepted');
      applyTheme();
      removeBanner(banner);
    });

    document.getElementById('medime-cookie-reject').addEventListener('click', function () {
      setConsent('rejected');
      try { localStorage.removeItem(THEME_KEY); } catch (e) {}
      document.documentElement.removeAttribute('data-theme');
      removeBanner(banner);
    });
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', init);
  } else {
    init();
  }
})();
