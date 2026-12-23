/* Runs before the page shows, so a dark theme never flashes white */
try {
  const l = JSON.parse(localStorage.getItem('look')) || {};
  if (l.theme === 'Dark') document.documentElement.dataset.theme = 'Dark';
} catch { /* first visit */ }
