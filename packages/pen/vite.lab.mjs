import { readdirSync, readFileSync } from 'node:fs'
import { join } from 'node:path'
import { defineConfig } from 'vite'

// The ink lab and the written lab, built into the editor's docs with the
// recorded cases:
//   docs/dist/lab/lab.html, docs/dist/lab/written.html and
//   docs/dist/lab/cases.json
// A case keeps only what the replay reads: the pen's hover moves and
// Safari's repeated moves go, so the lab replays it the same way.

const casesDir = join(import.meta.dirname, 'cases')

const compact = (events) => {
  const last = new Map()
  const down = new Set()
  return events.filter((event) => {
    if (event.kind === 'down') down.add(event.id)
    if (event.kind === 'move') {
      if (!down.has(event.id)) return false
      if (last.has(event.id) && event.t <= last.get(event.id)) return false
    }
    last.set(event.id, event.t)
    if (event.kind === 'up' || event.kind === 'cancel') down.delete(event.id)
    return true
  })
}

const cases = {
  name: 'pen-cases-file',
  generateBundle() {
    const number = (name) => Number(name.match(/\d+/)[0])
    const all = readdirSync(casesDir)
      .filter((name) => /^case-\d+\.json$/.test(name))
      .sort((a, b) => number(a) - number(b))
      .map((name) => {
        const one = JSON.parse(readFileSync(join(casesDir, name), 'utf8'))
        return { name: name.replace('.json', ''), ...one, events: compact(one.events) }
      })
    this.emitFile({ type: 'asset', fileName: 'cases.json', source: JSON.stringify(all) })
  },
}

export default defineConfig({
  base: './',
  plugins: [cases],
  build: {
    outDir: '../../docs/dist/lab',
    emptyOutDir: true,
    rollupOptions: { input: { lab: 'lab.html', written: 'written.html' } },
  },
})
