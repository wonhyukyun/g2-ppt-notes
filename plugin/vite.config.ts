import { defineConfig } from 'vite';
export default defineConfig({
  base: './',
  build: {
    outDir: 'dist',
    emptyOutDir: true,
    target: 'es2020',
    rollupOptions: {
      output: {
        // pdf.js 워커(.mjs)를 .js 로: 어떤 서버·WebView든 자바스크립트 MIME으로 내려주도록
        assetFileNames: (a) => (a.name?.endsWith('.mjs') ? 'assets/[name]-[hash].js' : 'assets/[name]-[hash][extname]'),
      },
    },
  },
  server: {
    // npm run dev 로 개발할 때 /ws 는 PC 서버(8790)로 넘김
    proxy: { '/ws': { target: 'ws://localhost:8790', ws: true } },
  },
});
