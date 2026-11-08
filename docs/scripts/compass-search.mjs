// Searches the first ring of Compass and the step sizes of the five strokes
// after a hue, on every core. With "grey", one cell stays grey and five hues
// are searched. With "free", all six cells are searched. With "five", the ring
// has five cells and no grey.
//
//   node docs/scripts/compass-search.mjs [seconds] [seed] [grey|free|five] [workers]
//
// The coverage uses reachOf from the Pen page, so it matches the page's numbers.

import {Worker, isMainThread, parentPort, workerData} from "node:worker_threads"
import {availableParallelism} from "node:os"
import {RULES, compassColor, moveAxes, reachOf, toLab, fit, HUES, SHADES, JND, fits, linear} from "../assets/lanes.js"

const seconds = Number(process.argv[2] || 120)
const seed = Number(process.argv[3] || 1)
const mode = isMainThread ? process.argv[4] || "grey" : workerData.mode
const workers = Number(process.argv[5] || availableParallelism())
const HUE_CELLS = mode === "free" ? 6 : 5

const STROKES = 5
const WEIGHTS = [0.3, 0.25, 0.2, 0.15, 0.1] // an early stroke counts more: few strokes should reach far
const PRECISION = 0.5                       // the weight of the fine colors at five strokes
const NEARNESS = 0.7                        // the weight of reaching saturated colors and greys
const FAR = 0.2                             // the Oklab distance at which a target counts as not reached
const GREY = {l: 0.6, c: 0, h: 0}
const RANGE = {l: [0.02, 0.4], c: [0.01, 0.2], h: [3, 120]}
const RATIO = [0.3, 1]                      // each stroke moves at most as far as the stroke before
const START = {l: [0.35, 0.92], strength: [0.4, 1]}
const KINDS = ["axes", "shades"]
const STEP_GENES = STROKES + 3 + 3 * (STROKES - 1)
const GENES = STEP_GENES + 3 * HUE_CELLS + 1
const MIN_GAP = 45                          // the fewest degrees between two hues of the first ring, so each cell is a different color

let state = seed >>> 0 || 1
const random = () => {
  state ^= state << 13; state >>>= 0
  state ^= state >>> 17
  state ^= state << 5; state >>>= 0
  return state / 4294967296
}

const logScale = ([lo, hi], u) => lo * (hi / lo) ** u
const linScale = ([lo, hi], u) => lo + (hi - lo) * u

function stepsOf(genome) {
  const steps = []
  let now = {l: logScale(RANGE.l, genome[STROKES]), c: logScale(RANGE.c, genome[STROKES + 1]), h: logScale(RANGE.h, genome[STROKES + 2])}
  for (let d = 0; d < STROKES; d++) {
    if (d > 0) {
      const at = STROKES + 3 + 3 * (d - 1)
      now = {l: now.l * linScale(RATIO, genome[at]), c: now.c * linScale(RATIO, genome[at + 1]), h: now.h * linScale(RATIO, genome[at + 2])}
    }
    steps.push({kind: KINDS[Math.floor(genome[d] * KINDS.length) % KINDS.length], ...now})
  }
  return steps
}

// The hues go clockwise from the one closest to red. Grey keeps its cell.
function startsOf(genome) {
  const cells = Array.from({length: HUE_CELLS}, (_, i) => STEP_GENES + 3 * i)
  const total = cells.reduce((sum, at) => sum + genome[at] + 1e-6, 0)
  const spare = 360 - MIN_GAP * HUE_CELLS
  let turn = genome[GENES - 1] * 360
  const hues = cells.map(at => {
    turn += MIN_GAP + (spare * (genome[at] + 1e-6)) / total
    const h = turn % 360
    const l = linScale(START.l, genome[at + 1])
    return {h, l, c: fit(l, 0.37, h) * linScale(START.strength, genome[at + 2])}
  }).sort((a, b) => a.h - b.h)
  const gap = h => Math.min(Math.abs(h - 25), 360 - Math.abs(h - 25))
  const first = hues.reduce((best, c, i) => (gap(c.h) < gap(hues[best].h) ? i : best), 0)
  const turned = [...hues.slice(first), ...hues.slice(0, first)]
  return mode === "grey" ? [turned[0], turned[1], turned[2], GREY, turned[3], turned[4]] : turned
}

function moveOf(step, i) {
  if (step.kind === "shades") return {l: SHADES[i][1] * step.l, c: SHADES[i][0] * step.c}
  return [{l: step.l}, {c: step.c}, {h: step.h}, {l: -step.l}, {c: -step.c}, {h: -step.h}][i]
}

const ruleOf = steps => ({next: (color, i, d) => moveAxes(color, moveOf(steps[d - 1], i), 1)})

function countFineCells() {
  const cells = new Set(), step = JND / 3
  for (let l = 0.12; l <= 0.98; l += step) for (let a = -0.4; a <= 0.4; a += step) for (let b = -0.4; b <= 0.4; b += step) {
    const c = Math.hypot(a, b), h = ((Math.atan2(b, a) * 180) / Math.PI + 360) % 360
    if (fits(linear(l, c, h))) cells.add(Math.floor((l - 0.12) / JND) * 10000 + Math.floor((a + 0.4) / JND) * 100 + Math.floor((b + 0.4) / JND))
  }
  return cells.size
}
const fineCells = countFineCells()

function strongest(h) {
  let best = {l: 0.5, c: 0, h}
  for (let l = 0.2; l <= 0.95; l += 0.005) {
    const c = fit(l, 0.37, h)
    if (c > best.c) best = {l, c, h}
  }
  return best
}
const saturated = Array.from({length: 24}, (_, i) => toLab(strongest(i * 15)))
const GREY_LEVELS = [0.12, 0.2, 0.35, 0.5, 0.65, 0.8, 0.92, 0.98]
const greys = GREY_LEVELS.map(l => toLab({l, c: 0, h: 0}))
const targets = [...saturated, ...greys]
const closeness = (best, from, to) => {
  let sum = 0
  for (let i = from; i < to; i++) sum += 1 - Math.min(Math.sqrt(best[i]) / FAR, 1)
  return sum / (to - from)
}

const startColors = HUES.map((_, hue) => compassColor(hue, 0, 0))

function measure(rule, starts = startColors) {
  const best = new Float64Array(targets.length).fill(Infinity)
  const see = color => {
    const q = toLab(color)
    for (let i = 0; i < targets.length; i++) {
      const t = targets[i], d = (q.l - t.l) ** 2 + (q.a - t.a) ** 2 + (q.b - t.b) ** 2
      if (d < best[i]) best[i] = d
    }
  }
  starts.forEach(see)
  const levels = []
  reachOf({next: (color, i, d, hue) => {
    const c = rule.next(color, i, d, hue)
    see(c)
    return c
  }}, (n, score) => levels.push({...score, saturated: closeness(best, 0, saturated.length), greys: closeness(best, saturated.length, targets.length), greyDistances: Array.from(best.slice(saturated.length), Math.sqrt)}), starts)
  const reach = levels.reduce((sum, level, i) => sum + WEIGHTS[i] * level.coverage, 0)
  const near = levels.reduce((sum, level, i) => sum + WEIGHTS[i] * (0.7 * level.saturated + 0.3 * level.greys), 0)
  const precision = levels[STROKES - 1].colors / fineCells
  return {levels, reach, near, precision, fitness: reach + PRECISION * precision + NEARNESS * near}
}

const scoreOf = genome => measure(ruleOf(stepsOf(genome)), startsOf(genome)).fitness

if (!isMainThread) {
  parentPort.on("message", ({index, genome}) => parentPort.postMessage({index, fitness: scoreOf(genome)}))
} else {
  await search()
}

async function search() {
  const pool = Array.from({length: workers}, () => new Worker(new URL(import.meta.url), {workerData: {mode}}))
  const evaluate = genomes => new Promise(resolve => {
    const fitness = new Array(genomes.length)
    let next = 0, done = 0
    pool.forEach(worker => {
      const send = () => {
        if (next < genomes.length) {
          worker.postMessage({index: next, genome: genomes[next]})
          next++
        }
      }
      worker.removeAllListeners("message")
      worker.on("message", answer => {
        fitness[answer.index] = answer.fitness
        if (++done === genomes.length) resolve(fitness)
        else send()
      })
      send()
    })
  })

  const started = Date.now()
  const POPULATION = Math.max(40, workers * 8), F = 0.7, CROSS = 0.8
  const firstGenomes = Array.from({length: POPULATION}, () => Array.from({length: GENES}, random))
  const firstScores = await evaluate(firstGenomes)
  const people = firstGenomes.map((genome, i) => ({genome, fitness: firstScores[i]}))
  let evaluations = POPULATION, generations = 0
  while ((Date.now() - started) / 1000 < seconds) {
    const trials = people.map(person => {
      const pick = () => people[Math.floor(random() * POPULATION)].genome
      const [a, b, c] = [pick(), pick(), pick()]
      const forced = Math.floor(random() * GENES)
      return person.genome.map((gene, k) => {
        if (k !== forced && random() > CROSS) return gene
        const value = a[k] + F * (b[k] - c[k])
        return ((value % 1) + 1) % 1
      })
    })
    const scores = await evaluate(trials)
    trials.forEach((genome, i) => {
      if (scores[i] >= people[i].fitness) people[i] = {genome, fitness: scores[i]}
    })
    evaluations += POPULATION
    generations++
  }
  await Promise.all(pool.map(worker => worker.terminate()))

  const best = people.reduce((a, b) => (b.fitness > a.fitness ? b : a))
  const steps = stepsOf(best.genome)
  const starts = startsOf(best.genome)
  const found = measure(ruleOf(steps), starts)

  const percent = list => list.map(v => `${Math.round(v * 100)}%`.padStart(5)).join("")
  const line = (name, m) => `${name.padEnd(22)} cover${percent(m.levels.map(l => l.coverage))}  sat${percent(m.levels.map(l => l.saturated))}  grey${percent(m.levels.map(l => l.greys))}  colors ${String(m.levels[4].colors).padStart(5)}  score ${m.fitness.toFixed(3)}`
  const greysOf = (name, m) => {
    console.log(`\n${name}: distance to each grey, after 1 to 5 strokes (0.02 is one visible step)`)
    GREY_LEVELS.forEach((l, g) => console.log(`  L ${l.toFixed(2)} ${m.levels.map(level => level.greyDistances[g].toFixed(3)).join("  ")}`))
  }

  console.log(`mode ${mode}, seed ${seed}, ${workers} workers, ${generations} generations, ${evaluations} rules in ${Math.round((Date.now() - started) / 1000)} s`)
  console.log(line("Found", found))
  const baselines = RULES.map(rule => [rule.name, measure(rule)])
  baselines.forEach(([name, m]) => console.log(line(name, m)))
  greysOf("Found", found)
  greysOf("Compass now", baselines[0][1])
  console.log("\nfirst ring")
  starts.forEach((c, i) => console.log(`${i}  L ${c.l.toFixed(3)}  C ${c.c.toFixed(3)}  H ${c.h.toFixed(1)}`))
  console.log("\nstroke  kind    lightness  strength  hue")
  steps.forEach((s, d) => console.log(`${String(d + 1).padEnd(7)} ${s.kind.padEnd(7)} ${s.l.toFixed(3).padEnd(10)} ${s.c.toFixed(3).padEnd(9)} ${s.h.toFixed(1)}`))
  console.log("\n" + JSON.stringify({starts: starts.map(c => ({l: +c.l.toFixed(4), c: +c.c.toFixed(4), h: +c.h.toFixed(2)})), steps: steps.map(s => ({kind: s.kind, l: +s.l.toFixed(4), c: +s.c.toFixed(4), h: +s.h.toFixed(2)}))}))
}
