import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';
import tailwindcss from '@tailwindcss/vite';

export default defineConfig({
  plugins: [react(), tailwindcss()],
  // Only for "npm run dev". In Docker and on AWS, nginx does this job.
  server: {
    port: 3000,
    // Send API requests to the backend.
    proxy: { '/api': process.env.BACKEND_URL || 'http://localhost:5000' },
  },
});
