/* MediMe theme toggle — localStorage persistence, 200ms CSS transitions */
(function () {
  var STORAGE_KEY = 'medime-theme';
  var root = document.documentElement;

  function applyTheme(dark) {
    root.setAttribute('data-theme', dark ? 'dark' : 'light');
    document.querySelectorAll('.theme-toggle').forEach(function (btn) {
      btn.setAttribute('title', dark ? 'Switch to light mode' : 'Switch to dark mode');
      btn.setAttribute('aria-label', dark ? 'Switch to light mode' : 'Switch to dark mode');
      btn.innerHTML = dark
        ? '<svg xmlns="http://www.w3.org/2000/svg" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="4"/><path d="M12 2v2M12 20v2M4.93 4.93l1.41 1.41M17.66 17.66l1.41 1.41M2 12h2M20 12h2M6.34 17.66l-1.41 1.41M19.07 4.93l-1.41 1.41"/></svg>'
        : '<svg xmlns="http://www.w3.org/2000/svg" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M21 12.79A9 9 0 1 1 11.21 3 7 7 0 0 0 21 12.79z"/></svg>';
    });
    document.querySelectorAll('img[src*="MediMe_logo"], img[src*="MediMe_Logo"]').forEach(function (img) {
      if (dark) {
        if (!img.dataset.lightSrc) img.dataset.lightSrc = img.src;
        img.src = img.src.replace(/MediMe_logo\.svg/i, 'MediMe_Logo_White.svg');
      } else if (img.dataset.lightSrc) {
        img.src = img.dataset.lightSrc;
      }
    });
  }

  function isDark() { return localStorage.getItem(STORAGE_KEY) === 'dark'; }

  function consentGiven() {
    return !window.CookieConsent || window.CookieConsent.isAccepted();
  }

  function toggle() {
    var next = !isDark();
    if (consentGiven()) {
      localStorage.setItem(STORAGE_KEY, next ? 'dark' : 'light');
    }
    applyTheme(next);
  }

  applyTheme(isDark());

  document.addEventListener('DOMContentLoaded', function () {
    applyTheme(isDark());
    document.querySelectorAll('.theme-toggle').forEach(function (btn) {
      btn.addEventListener('click', toggle);
    });
  });

  window.addEventListener('cookieConsentGranted', function () {
    var dark = root.getAttribute('data-theme') === 'dark';
    try { localStorage.setItem(STORAGE_KEY, dark ? 'dark' : 'light'); } catch (e) {}
  });
})();
