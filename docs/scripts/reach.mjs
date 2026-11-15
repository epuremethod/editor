// Measures how far the color pickers of the Pen page reach, before and after
// the strength became a share, and why the 36 palettes of art works were hard
// to use. The numbers of the Pen page on reach, on Compass and on the old
// palettes come from here.
//
//   node docs/scripts/reach.mjs
//
// The old palettes are read from the commit before they were removed.

import {execFileSync} from "node:child_process"
import {
  collect, gesture, PICKERS, toLab, toShare, toBox, fromBox, ringPick, shown, most, strongest, fit, linear, compassNext, reachOf,
  HUES, compassColor, DARK, LIGHT, start, TEXT, FIRST_STEP,
  startStep, stepNext, HOP,
} from "../assets/lanes.js"
import {PALETTES} from "../assets/palettes.js"

const OLD_COMMIT = "99fadd9"
const JND = 0.02

const fromByte = v => { const s = v / 255; return s <= 0.04045 ? s / 12.92 : ((s + 0.055) / 1.055) ** 2.4 }
function ofHex(hex) {
  const [r, g, b] = [1, 3, 5].map(i => fromByte(parseInt(hex.slice(i, i + 2), 16)))
  const l = Math.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
  const m = Math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
  const s = Math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
  const L = 0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s
  const A = 1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s
  const B = 0.0259040371 * l + 0.7827717662 * m - 0.808675766 * s
  return {l: L, c: Math.hypot(A, B), h: ((Math.atan2(B, A) * 180) / Math.PI + 360) % 360}
}
const toScreen = v => (v <= 0.0031308 ? 12.92 * v : 1.055 * v ** (1 / 2.4) - 0.055)
const hexOf = c => "#" + linear(c.l, fit(c.l, c.c, c.h), c.h).map(v => Math.round(toScreen(Math.max(0, Math.min(1, v))) * 255).toString(16).padStart(2, "0")).join("")
const gap = (p, q) => { const a = toLab(p), b = toLab(q); return Math.hypot(a.l - b.l, a.a - b.a, a.b - b.b) }
const pct = v => `${Math.round(v * 100)}%`
const d3 = v => v.toFixed(3)

const TARGETS = [
  {name: "magenta", hex: "#c633d5"},
  {name: "green", hex: "#53d769"},
  {name: "yellow", hex: "#fed030"},
].map(t => ({...t, color: ofHex(t.hex)}))

// A collector that also keeps the distance to each target.
function nearCollect() {
  const found = collect()
  const best = TARGETS.map(() => Infinity)
  const take = c => {
    found.take(c)
    TARGETS.forEach((t, i) => { const d = gap(c, t.color); if (d < best[i]) best[i] = d })
  }
  return {...found, take, best}
}

console.log("Targets")
for (const t of TARGETS) {
  const q = toShare(t.color)
  console.log(`  ${t.name} ${t.hex}  L ${d3(t.color.l)} C ${d3(t.color.c)} h ${t.color.h.toFixed(0)}  share ${d3(q.s)}  strongest at this L and h ${d3(fit(t.color.l, 0.37, t.color.h))}`)
}

// ── Lightness ends ─────────────────────────────────────────────────────────

const luminance = l => l ** 3
const contrast = (y1, y2) => (Math.max(y1, y2) + 0.05) / (Math.min(y1, y2) + 0.05)
console.log("\nLightness ends: grey, contrast with pure black or pure white")
for (const l of [0.25, 0.95, DARK, LIGHT]) {
  const y = luminance(l)
  console.log(`  L ${l.toFixed(2)}  ${hexOf({l, c: 0, h: 0})}  vs black ${contrast(y, 0).toFixed(2)}:1  vs white ${contrast(y, 1).toFixed(2)}:1`)
}

// ── The hue ring from the yellow ─────────────────────────────────────────

// Before the tone, the hue ring kept the share and the lightness L.
const strongestChroma = h => { let best = 0; for (let l = 0.05; l < 1; l += 0.001) best = Math.max(best, most(l, h)); return best }
const yellow = TARGETS[2].color
const parts = Array.from({length: 360}, (_, h) => fromBox({h, s: 1, t: 0.5}).c / strongestChroma(h))
console.log(`\nFull strength at tone 0.5, against the strongest chroma of the hue: mean ${pct(parts.reduce((a, b) => a + b) / 360)}, worst ${pct(Math.min(...parts))} at ${parts.indexOf(Math.min(...parts))}°`)
console.log("\nThe hue ring from the yellow: chroma, and its part of the strongest chroma of the hue")
for (const [name, h] of [["red", 27], ["green", 150], ["blue", 255], ["magenta", 330]]) {
  const before = toShare(yellow).s * most(yellow.l, h)
  const now = fromBox({...toBox(yellow), h})
  const top = strongestChroma(h)
  console.log(`  ${name.padEnd(8)} before C ${d3(before)} (${pct(before / top)})  now L ${d3(now.l)} C ${d3(now.c)} (${pct(now.c / top)})`)
}

// ── The hue ring from a weak color ───────────────────────────────────────

// Before the blend, the tone was placed on the strongest color of the hue,
// whatever the strength.
const kindLight = (t, h) => { const top = strongest(h).l; return t <= 0.5 ? DARK + (top - DARK) * t * 2 : top + (LIGHT - top) * (t - 0.5) * 2 }
const kindTone = (l, h) => { let lo = 0, hi = 1; for (let i = 0; i < 40; i++) { const m = (lo + hi) / 2; if (kindLight(m, h) < l) lo = m; else hi = m } return (lo + hi) / 2 }
const kindRing = (c, h) => { const s = toShare(c).s, l = kindLight(kindTone(c.l, c.h), h); return {l, c: s * most(l, h), h} }
const cream = ofHex("#dfe0c3"), brown = ofHex("#a5867c")
const spread = ring => { let lo = 1, hi = 0; for (let h = 0; h < 360; h++) { const l = ring(h).l; lo = Math.min(lo, l); hi = Math.max(hi, l) } return `${d3(hi - lo)} (${d3(lo)} to ${d3(hi)})` }
console.log(`\nThe hue ring from #dfe0c3 (L ${d3(cream.l)}, share ${d3(toShare(cream).s)}); #a5867c is L ${d3(brown.l)}, share ${d3(toShare(brown).s)}, hue ${brown.h.toFixed(0)}`)
console.log(`  at the hue of #a5867c: before L ${d3(kindRing(cream, brown.h).l)} C ${d3(kindRing(cream, brown.h).c)}, now L ${d3(fromBox({...toBox(cream), h: brown.h}).l)} C ${d3(fromBox({...toBox(cream), h: brown.h}).c)}`)
console.log(`  lightness over the whole ring: before ${spread(h => kindRing(cream, h))}, now ${spread(h => fromBox({...toBox(cream), h}))}`)
// Before, the strength ring kept the tone; now it keeps the lightness.
console.log("The strength ring of a vivid color, to grey: lightness at share 1, 0.5, 0, keeping the tone, then as now")
for (const [name, h] of [["yellow", 95], ["blue", 255]]) {
  const vivid = strongest(h)
  console.log(`  ${name.padEnd(7)} tone kept ${[1, 0.5, 0].map(s => d3(fromBox({h, s, t: 0.5}).l)).join(" ")}   now ${[0, -Math.PI / 2, -Math.PI].map(a => d3(ringPick(vivid, "c", a, false, false).l)).join(" ")}`)
}

// ── One gesture ───────────────────────────────────────────────────────────

const slots = start()
const STARTS = [
  {name: "dark text", color: {l: TEXT.light, c: 0, h: 0}},
  {name: "light text", color: {l: TEXT.dark, c: 0, h: 0}},
  ...slots.slice(1).map(s => ({name: s.name, color: s})),
  {name: "mid grey", color: {l: 0.6, c: 0, h: 0}},
  {name: "strong yellow", color: TARGETS[2].color},
  {name: "strong magenta", color: TARGETS[0].color},
]

for (const [form, steps] of [["smooth", 0], ["hexagons", 12]]) {
  console.log(`\nOne gesture, hue then strength then lightness, ${form}: coverage, and distance to magenta, green, yellow`)
  for (const s of STARTS) {
    const cells = Object.entries(PICKERS).map(([key, picker]) => {
      const found = nearCollect()
      gesture(picker, s.color, found.take, steps)
      return `${key.padEnd(6)} ${pct(found.score().coverage).padStart(4)} ${found.best.map(d3).join(" ")}`
    })
    console.log(`  ${s.name.padEnd(15)} ${cells.join("   ")}`)
  }
}

// The path of one smooth gesture to each target: the hue ring turns to its
// hue, the strength ring to its share, the tone ring to its tone. Right of
// the path raises a value toward its top, left lowers it toward its bottom.
const sideAngle = (now, target) => Math.PI * (target >= now ? (target - now) / (1 - now || 1) : (target - now) / (now || 1))
console.log("\nOne smooth gesture now, the path to each target: distance to magenta, green, yellow")
for (const s of STARTS) {
  const distances = TARGETS.map(t => {
    const q = toBox(t.color)
    const a = ringPick(s.color, "h", ((((q.h - toBox(s.color).h + 540) % 360) - 180) * Math.PI) / 180, false, false)
    const b = ringPick(a, "c", sideAngle(toBox(a).s, q.s), false, false)
    const c = ringPick(b, "l", sideAngle(toBox(b).t, q.t), false, false)
    return d3(gap(shown(c), t.color))
  })
  console.log(`  ${s.name.padEnd(15)} ${distances.join(" ")}`)
}

// ── Compass ───────────────────────────────────────────────────────────────

// Compass before the share: the searched first ring of All colors and the
// searched steps in chroma, clipped by fit.
const OLD_ALL = [{l: 0.6272, c: 0.2783, h: 327.31}, {l: 0.4951, c: 0.2346, h: 266.31}, {l: 0.7093, c: 0.1821, h: 131.97}, {l: 0.5056, c: 0.154, h: 37.73}, {l: 0.7922, c: 0.1021, h: 181.42}]
const OLD_STEPS = [{l: 0.223, c: 0.1263, h: 45.43}, {l: 0.1013, c: 0.0874, h: 31.92}, {l: 0.0607, c: 0.0641, h: 20.82}, {l: 0.0348, c: 0.0485, h: 6.8}, {l: 0.0191, c: 0.0233, h: 4}]
function oldMove(color, move) {
  const l = Math.max(0.12, Math.min(0.98, color.l + (move.l || 0)))
  const h = (color.h + (move.h || 0) + 360) % 360
  return {l, c: fit(l, Math.max(0, Math.min(0.37, color.c + (move.c || 0))), h), h}
}
const axis = (step, i) => [{l: step.l}, {c: step.c}, {h: step.h}, {l: -step.l}, {c: -step.c}, {h: -step.h}][i]
const OLD_COMPASS = {next: (color, i, d) => oldMove(color, axis(OLD_STEPS[d - 1], i))}
const NEW_COMPASS = {next: (color, i, d) => compassNext({level: d, color}, i)}
const NEW_ALL = HUES.map((_, i) => compassColor(i))

function compassReach(rule, starts, targets = TARGETS.map(t => t.color)) {
  const best = targets.map(() => Infinity)
  const levels = []
  const see = c => targets.forEach((t, i) => { const d = gap(c, t); if (d < best[i]) best[i] = d })
  starts.forEach(see)
  reachOf({next: (c, i, d, hue) => { const n = rule.next(c, i, d, hue); see(n); return n }}, (n, score) => levels.push({...score, best: [...best]}), starts)
  return levels
}

console.log("\nCompass from All colors: strokes, coverage, colors, distance to magenta, green, yellow")
for (const [name, rule, starts] of [["before", OLD_COMPASS, OLD_ALL], ["now", NEW_COMPASS, NEW_ALL]]) {
  compassReach(rule, starts).forEach((level, n) => console.log(`  ${name.padEnd(7)} ${n + 1}  ${pct(level.coverage).padStart(4)}  ${String(level.colors).padStart(5)}  ${level.best.map(d3).join(" ")}`))
}
const GREYS = [DARK, 0.5, 0.92, LIGHT].map(l => ({l, c: 0, h: 0}))
console.log("\nCompass from All colors: distance to the greys at L " + GREYS.map(g => g.l).join(", ") + ", after 1, 2 and 3 strokes")
for (const [name, rule, starts] of [["before", OLD_COMPASS, OLD_ALL], ["now", NEW_COMPASS, NEW_ALL]]) {
  const levels = compassReach(rule, starts, GREYS)
  GREYS.forEach((g, i) => console.log(`  ${name.padEnd(7)} L ${g.l.toFixed(2)}  ${levels.slice(0, 3).map(level => d3(level.best[i])).join(" ")}`))
}
console.log(`  first step now: tone ${d3(FIRST_STEP.l)} share ${FIRST_STEP.c} h ${FIRST_STEP.h}, then each stroke half as far`)

// ── Steps ─────────────────────────────────────────────────────────────────

// Every state of Steps within a number of strokes after a color, each state
// once: its color, its notches and the way each value last moved.
const STEP_TARGETS = [...TARGETS.map(t => ({name: t.name, color: t.color})), {name: "white", color: {l: LIGHT, c: 0, h: 0}}, {name: "black", color: {l: DARK, c: 0, h: 0}}, {name: "middle grey", color: {l: 0.5, c: 0, h: 0}}]
const stepKey = st => { const q = toBox(st.color); return [q.h.toFixed(3), q.s.toFixed(4), q.t.toFixed(4), st.notch.l, st.notch.c, st.notch.h, st.way.l || 0, st.way.c || 0, st.way.h || 0].join() }
function stepsReach(strokes, keep = () => true) {
  const found = collect(), seen = new Set(), levels = []
  const best = STEP_TARGETS.map(() => Infinity)
  const see = c => { found.take(c); STEP_TARGETS.forEach((t, i) => { const d = gap(c, t.color); if (d < best[i]) best[i] = d }) }
  let frontier = PALETTES.find(p => p.name === "Steps").colors.map(startStep)
  frontier.forEach(st => { seen.add(stepKey(st)); see(st.color) })
  for (let n = 1; n <= strokes && frontier.length; n++) {
    const next = []
    for (const st of frontier) for (let i = 0; i < 6; i++) {
      const moved = stepNext(st, i)
      if (!moved || !keep(moved)) continue
      const key = stepKey(moved)
      if (seen.has(key)) continue
      seen.add(key)
      next.push(moved)
      see(moved.color)
    }
    frontier = next
    levels.push({...found.score(), best: [...best], states: seen.size})
  }
  return {levels, found}
}
const coarse = stepsReach(100, st => st.notch.l === 0.25 && st.notch.c === 0.25 && st.notch.h === 18)
const coarseColors = new Set()
{
  let frontier = PALETTES.find(p => p.name === "Steps").colors.map(startStep), seen = new Set(frontier.map(stepKey))
  frontier.forEach(st => coarseColors.add(hexOf(st.color)))
  while (frontier.length) {
    const next = []
    for (const st of frontier) for (let i = 0; i < 6; i++) {
      const moved = stepNext(st, i)
      if (!moved || moved.notch.l !== 0.25 || moved.notch.c !== 0.25 || moved.notch.h !== 18) continue
      const key = [hexOf(moved.color), toBox(moved.color).h.toFixed(3)].join()
      if (seen.has(key)) continue
      seen.add(key); next.push(moved); coarseColors.add(hexOf(moved.color))
    }
    frontier = next
  }
}
console.log(`\nSteps, without a turn back: ${coarseColors.size} different colors in sRGB bytes, the longest path ${coarse.levels.length} strokes`)
const STROKES_MAX = 8
const steps = stepsReach(STROKES_MAX)
const allColors = compassReach(NEW_COMPASS, NEW_ALL, STEP_TARGETS.map(t => t.color))
const firstWithin = levels => STEP_TARGETS.map((_, i) => { const n = levels.findIndex(level => level.best[i] <= 2 * JND / 2); return n < 0 ? `more than ${levels.length}` : String(n + 1) })
console.log("Steps and All colors: strokes after the color, coverage, colors")
steps.levels.forEach((level, n) => console.log(`  ${n + 1}  Steps ${pct(level.coverage).padStart(4)} ${String(level.colors).padStart(5)}${allColors[n] ? `   All colors ${pct(allColors[n].coverage).padStart(4)} ${String(allColors[n].colors).padStart(5)}` : ""}`))
console.log("Strokes until within 0.02 of " + STEP_TARGETS.map(t => t.name).join(", "))
console.log(`  Steps       ${firstWithin(steps.levels).join(", ")}`)
console.log(`  All colors  ${firstWithin(allColors).join(", ")}`)

// ── The 36 palettes ───────────────────────────────────────────────────────

const source = execFileSync("git", ["show", `${OLD_COMMIT}:docs/assets/palettes.js`], {encoding: "utf8"})
const OLD = (await import("data:text/javascript," + encodeURIComponent(source))).PALETTES
const palettes = OLD.flatMap(family => family.palettes.filter(p => !p.dark && p.name !== "All colors").map(p => ({...p, family: family.name})))
const colors = palettes.flatMap((p, i) => p.colors.map(c => ({...c, palette: i})))
const shares = colors.map(c => toShare(c).s).sort((a, b) => a - b)
const median = list => list[Math.floor(list.length / 2)]
const greys = colors.filter(c => c.c < 0.03)
const hueSpread = p => {
  const hues = p.colors.filter(c => c.c >= 0.03).map(c => c.h).sort((a, b) => a - b)
  if (hues.length < 2) return 0
  const gaps = hues.map((h, i) => (i ? h - hues[i - 1] : h + 360 - hues[hues.length - 1]))
  return 360 - Math.max(...gaps)
}
const range = list => Math.max(...list) - Math.min(...list)
let twins = 0
for (const c of colors) if (colors.some(o => o.palette !== c.palette && gap(c, o) < 2 * JND)) twins++
let pairsInside = 0, closeInside = 0
for (const p of palettes) for (let i = 0; i < 5; i++) for (let j = i + 1; j < 5; j++) { pairsInside++; if (gap(p.colors[i], p.colors[j]) < 0.08) closeInside++ }

console.log(`\nThe ${palettes.length} palettes of art works, ${colors.length} colors`)
console.log(`  share of the strongest color: median ${d3(median(shares))}, at 0.9 or more ${pct(shares.filter(s => s >= 0.9).length / shares.length)}, under 0.5 ${pct(shares.filter(s => s < 0.5).length / shares.length)}`)
console.log(`  greys (chroma under 0.03): ${greys.length} of ${colors.length}`)
console.log(`  hue spread inside a palette: median ${Math.round(median(palettes.map(hueSpread).sort((a, b) => a - b)))}°, under 90° in ${palettes.filter(p => hueSpread(p) < 90).length} palettes`)
console.log(`  lightness range inside a palette: median ${d3(median(palettes.map(p => range(p.colors.map(c => c.l))).sort((a, b) => a - b)))}`)
console.log(`  colors with a near twin (under ${2 * JND} in Oklab) in another palette: ${twins} of ${colors.length}`)
console.log(`  pairs inside a palette closer than 0.08: ${closeInside} of ${pairsInside}`)
for (const [n, label] of [[1, "one stroke"], [2, "two strokes"]]) {
  const best = TARGETS.map(() => Infinity), within = TARGETS.map(() => 0)
  for (const p of palettes) {
    const levels = compassReach(OLD_COMPASS, p.colors)
    levels[n - 1].best.forEach((d, i) => { best[i] = Math.min(best[i], d); if (d < 2 * JND) within[i]++ })
  }
  console.log(`  after ${label} of the old Compass: best distance ${best.map(d3).join(" ")}, palettes within ${2 * JND}: ${within.join(" ")}`)
}
