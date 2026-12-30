import react from '@vitejs/plugin-react';
import { defineConfig } from 'vitest/config';

export default defineConfig({
  plugins: [react()],
  build: {
    // The site's security rules allow fonts as files, not inlined in the CSS.
    assetsInlineLimit: 0,
    rollupOptions: {
      input: {
        // Customer ordering site at /, admin console at /admin/.
        main: 'index.html',
        admin: 'admin/index.html',
      },
    },
  },
  test: { environment: 'jsdom' },
});
