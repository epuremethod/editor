import {epureVitest} from "@epure/vitest"
import {defineConfig} from "vitest/config"

export default defineConfig({
  // One jsdom document holds one focus, and the view's box and widgets
  // close when they lose it, so the scenarios run one at a time.
  plugins: [epureVitest({concurrent: false})],
  test: {
    include: ["src/design/**/*.feature"],
    environment: "jsdom",
  },
})
