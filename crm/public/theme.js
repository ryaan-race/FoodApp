// Applies the saved theme before first paint (default: dark). This is a file, not
// an inline script, because the Content-Security-Policy blocks inline scripts.
try {
  document.documentElement.dataset.theme = localStorage.getItem('hk_theme') || 'dark';
} catch {
  document.documentElement.dataset.theme = 'dark';
}
