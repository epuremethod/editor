// node probe/check.mjs <journal>.ndjson …
// Prints what each journal of an app holds (probe/proc-watch.js).

import { readFileSync } from 'node:fs'
import { watchReport } from './reads.mjs'

for (const path of process.argv.slice(2)) {
  const all = readFileSync(path, 'utf8').split('\n').filter(Boolean).map((line) => JSON.parse(line))
  const log = { meta: all.find((line) => line.k === 'meta'), lines: all.filter((line) => line.k !== 'meta') }
  console.log(`${path}\n${watchReport(log)}\n`)
}
