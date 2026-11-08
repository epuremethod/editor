import { defineConfig } from 'vite'

// The pen's playground, built into the editor's docs:
//   docs/dist/pen-demo/index.html

export default defineConfig({
  base: './',
  build: {
    outDir: '../../docs/dist/pen-demo',
    emptyOutDir: true,
    rollupOptions: { input: { index: 'index.html' } },
  },
})
