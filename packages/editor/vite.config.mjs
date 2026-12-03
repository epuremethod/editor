import {defineConfig} from "vite"

// The browser test build goes to its own folder: `dist` holds the library
// that esbuild writes, and a build there would empty it.
export default defineConfig({
  build: {outDir: "dist-app"},
  server: {port: 8090, strictPort: true},
  preview: {port: 8090, strictPort: true},
})
