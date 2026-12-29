import react from '@vitejs/plugin-react';
import { defineConfig } from 'vitest/config';

export default defineConfig({
  plugins: [react()],
  build: {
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
