// A prototype of the pen's lanes, drawn in each element ".lanes" of the
// page: hold one finger still, then move into a lane; the lift chooses. A
// drag that does not hold first draws ink. Under a free color, selectors
// fork without end: hue, then strength, then lightness, then hue again.
// The settings ring holds how a color is chosen: rings, turns or compass,
// and the form of the first two: smooth, or hexagons. The Gaps switch paints the
// values of the first two that do not fit in sRGB.

import {PALETTES} from "./palettes.js"
import {REFERENCES} from "./references.js"

const HOLD = 330        // ms still before the lanes open
const SLOP = 7          // px a finger may move and still hold
const DEAD = 16         // px around the center that chooses nothing
const BUTTONS = 36      // px from the center to the lane buttons
const ENTER = BUTTONS   // px from the center where a lane is entered
const GAP = 12          // px between strokes that make one ink group
const TAP = 14          // px around a stroke where a finger selects it
const BOX = 8           // px from the selection to its dashed box
const UPRIGHT = 2       // a finger scrolls when its first move is this many times more vertical than sideways
const SIGN = 22         // px around the delete sign that a touch hits
const SAMPLE = 1.5      // px between the points of a stroke the eraser cuts
const CRUMB = 2         // px under which a piece the eraser leaves goes away
const KEEP = 16         // px around the entry where the lift keeps the color
const SWATCH = {x: 190, y: 170} // px from the center to the color's preview
const GAUGE = {w: 132, h: 62, margin: 14} // the width's preview, in a corner, at its smallest
const DOUBLE = 36       // px up that double the width, and down that halve it
const MAX_WIDTH = 192   // the widest line

// The widths of the width cell: four equal steps in each octave from 0.0625,
// so a step grows with the width, up to MAX_WIDTH.
const WIDTHS = Array.from({length: 12}, (_, octave) => 0.0625 * 2 ** octave)
  .flatMap(low => [low, low * 1.25, low * 1.5, low * 1.75])
  .filter(width => width <= MAX_WIDTH)
function stepWidth(width, steps) {
  const nearest = WIDTHS.reduce((best, one, i) => (Math.abs(one - width) < Math.abs(WIDTHS[best] - width) ? i : best), 0)
  return WIDTHS[clamp(nearest + steps, 0, WIDTHS.length - 1)]
}

// Rings: each ring is a fan from an apex behind its entry. The angle picks
// the value; leaving the ring keeps it, and the next ring opens there.
const APEX = 60         // px from a ring's apex to its inner edge
const DEPTH = 56        // px from a ring's inner edge to its outer edge
const TURNS = 2         // times every value comes round in a full circle
const HALF = Math.PI / TURNS // rad on each side of a ring's axis, shown at first: every value once
const RING_STEPS = 12   // hexagons of a ring for every value once
const PEEK = 0.3        // rad on each side of the next ring's axis, shown ahead

// Turns: each selector is a fan from the point of a turn. The distance from
// that point changes the value; a sharp turn keeps it, and the next fan
// opens from the corner, in the new direction.
const FULL = {h: 240, c: 120, l: 120} // px of a fan for every value once and back
const STEPS = 12        // hexagons of a fan, from its point to FULL
const FAN = 0.65        // rad on each side of a fan's axis
const BACK = 60         // px from a fan's apex back of its point, so it starts wide
const SAFE = 36         // px from a fan's point where its value does not change
const WINDOW = 30       // px of path that give the finger's direction
const EASE = 60         // px of path over which the heading follows the finger
const SHARP = 1.25      // rad from the heading that make a turn
const REVERSE = 2.4     // rad from the heading that go back, not turn
const HOME = 18         // px around a fan's point where the finger closes it
const HEX = 11          // px from a hexagon's center to a corner

// Compass: short strokes across glued hexagons, always the same for the same
// color. The first stroke's direction is the hue, and the second is the tone.
// Every further stroke moves one value by half of the step before. No value
// depends on the color before the first stroke.
const CELL = 18         // px from a hexagon's center to a corner
const HOP = CELL * Math.sqrt(3) // px between the centers of two neighbors
const STROKE = HOP * 0.75 // px from a center where the stroke counts and the next group opens
// From docs/scripts/compass-search.mjs, mode free, seed 2, with hues at least 45° apart.
const FIRST_RING = [
  {l: 0.6428, c: 0.2174, h: 12.28},
  {l: 0.4481, c: 0.0671, h: 76.92},
  {l: 0.8888, c: 0.2248, h: 139.05},
  {l: 0.7775, c: 0.1147, h: 198.51},
  {l: 0.4989, c: 0.2801, h: 266.44},
  {l: 0.5637, c: 0.2438, h: 316.3},
]
const HUES = FIRST_RING.map(c => c.h)
const SHADES = [[0, 1], [1, 1], [1, -1], [0, -1], [-1, -1], [-1, 1]] // [stronger, lighter] of each direction
const FINE = [{l: 0.18}, {c: 0.08}, {h: 60}, {l: -0.18}, {c: -0.08}, {h: -60}] // each direction is the opposite of the one three places on

const TEXT = {light: 0.18, dark: 0.93} // the lightness of the text color in each theme
const DARK = 0.25       // the darkest lightness
const LIGHT = 0.95      // the lightest lightness
const OUT_OF_RANGE = "#2b2b2b" // a hue or a lightness that does not fit in sRGB
const GREY = 0.02       // the strength under which a color has no visible hue
const TINT = 0.15       // the strength a hue gives to a grey
const TINT_LIGHT = 0.55 // the least lightness a hue gives to a grey

const LABELS = {
  rings: "Ring", turns: "Fan", compass: "Compass", smooth: "smooth", hexagons: "hexagons", gaps: "gaps", light: "light", dark: "dark",
  right: "right hand", left: "left hand",
}
const PARAMS = ["h", "c", "l"]
const NAMES = {h: "hue", l: "lightness", c: "strength"}
const next = param => PARAMS[(PARAMS.indexOf(param) + 1) % PARAMS.length]

const clamp = (v, a, b) => Math.max(a, Math.min(b, v))
const mix = (a, b, t) => a + (b - a) * t
const copy = c => ({...c})
const add = (a, b) => ({x: a.x + b.x, y: a.y + b.y})
const sub = (a, b) => ({x: a.x - b.x, y: a.y - b.y})
const scale = (a, k) => ({x: a.x * k, y: a.y * k})
const dot = (a, b) => a.x * b.x + a.y * b.y
const cross = (a, b) => a.x * b.y - a.y * b.x
const dist = (a, b) => Math.hypot(a.x - b.x, a.y - b.y)
// The distance from q to the segment from a to b.
const toSegment = (q, a, b) => {
  const ab = sub(b, a)
  const t = clamp(dot(sub(q, a), ab) / (dot(ab, ab) || 1), 0, 1)
  return dist(q, add(a, scale(ab, t)))
}
const unit = a => scale(a, 1 / (Math.hypot(a.x, a.y) || 1))
// A quarter turn to the right of a finger that moves along u.
const right = u => ({x: -u.y, y: u.x})
const turned = (u, a) => ({x: u.x * Math.cos(a) - u.y * Math.sin(a), y: u.x * Math.sin(a) + u.y * Math.cos(a)})

// The six slots, in OKLCH.
const start = () => [
  {l: 0.18, c: 0, h: 0, name: "text"},
  {l: 0.534, c: 0.097, h: 224, name: "accent"},
  {l: 0.608, c: 0.204, h: 24, name: "red"},
  {l: 0.623, c: 0.182, h: 258, name: "blue"},
  {l: 0.624, c: 0.128, h: 158, name: "green"},
  {l: 0.775, c: 0.162, h: 72, name: "amber"},
]

// Two kinds of ring, clockwise from the top. A first ring has eight lanes:
// six colors glued around the center on the strong side, the width directly
// right and More just below it. Every other ring is a center hexagon with up
// to six glued neighbors. More is always at the lower right, and opens the
// next ring centered on the finger; a ring with no More leaves that place
// empty. These rings are for a right hand: the left is its strong side, the
// right its weak side. A left hand mirrors every ring. The hand switch stays
// at the top, the place that a mirror does not move, so it stays under the
// finger when it flips.
const LANES = 8
const color = slot => ({slot})
const isSwitch = item => item === "hand" || item === "gaps" || item === "form" || item === "theme"
const RINGS = [
  [color(3), color(4), "width", "more", color(5), color(2), color(0), color(1)],
  ["undo", "redo", "more", "paint", "pen", "eraser"],
  ["hand", null, null, "theme", "color", null],
  ["form", "gaps", null, {selector: "compass"}, {selector: "rings"}, {selector: "turns"}],
  [{hue: 0}, "palette", "width", "more", {hue: 1}, {hue: 2}, {hue: 3}, {hue: 4}],
]
const COMPASS_RING = 4  // the first ring under Compass: five colors of the palette, the Palette cell, the width and More
const FAMILIES_PAGE = RINGS.length
RINGS.push(PALETTES.map((_, family) => ({family})))
const PALETTES_PAGE = RINGS.length
PALETTES.forEach((family, f) => RINGS.push(family.palettes.map((_, p) => ({palette: [f, p]}))))
const COLORS_PAGE = RINGS.length
PALETTES.forEach((family, f) => family.palettes.forEach((_, p) => RINGS.push([0, 1, null, 2, 3, 4].map(choice => (choice === null ? null : {choice, palette: [f, p]})))))
const isPaletteItem = item => !!item && item.palette !== undefined && item.choice === undefined
const opensRing = item => item === "more" || item === "color" || item === "palette" || isPaletteItem(item) || (!!item && item.family !== undefined)
function nextPage(item, page) {
  if (item === "color") return 3
  if (item === "palette") return FAMILIES_PAGE
  if (item.family !== undefined) return PALETTES_PAGE + item.family
  if (isPaletteItem(item)) return COLORS_PAGE + item.palette[0] * 6 + item.palette[1]
  return page === COMPASS_RING ? 1 : page + 1
}
const pairOfPage = page => [Math.floor((page - COLORS_PAGE) / 6), (page - COLORS_PAGE) % 6]
const WASH = 0.45       // the opacity of a watercolor stroke
const WEDGE = {inner: 16, outer: 46} // px from the center to the edges of a cell of a first ring
const WEDGE_MID = (WEDGE.inner + WEDGE.outer) / 2 // px from the center to the symbol of a cell
const AHEAD = 12        // px ahead of the finger where the next ring opens, so a move that goes on does not reach its More

// The preferences stay across a reload of the page.
const PREFS = "lanes.prefs"
const prefs = (() => {
  try { return JSON.parse(localStorage.getItem(PREFS)) || {} } catch { return {} }
})()
const remember = values => {
  Object.assign(prefs, values)
  try { localStorage.setItem(PREFS, JSON.stringify(prefs)) } catch {}
}
let hand = prefs.hand || "right"
const itemOf = (page, lane) => {
  const ring = RINGS[page]
  return ring[hand === "left" ? (ring.length - lane) % ring.length : lane]
}
const isFlower = page => RINGS[page].length === 6
const laneAngle = i => -Math.PI / 2 + (i * 2 * Math.PI) / LANES
const laneDir = i => ({x: Math.cos(laneAngle(i)), y: Math.sin(laneAngle(i))})
const laneOf = angle => {
  const turn = ((angle + Math.PI / 2) / (2 * Math.PI)) * LANES
  return ((Math.round(turn) % LANES) + LANES) % LANES
}

// ── Color ──────────────────────────────────────────────────────────────────

function linear(l, c, h) {
  const a = c * Math.cos((h * Math.PI) / 180)
  const b = c * Math.sin((h * Math.PI) / 180)
  const L = (l + 0.3963377774 * a + 0.2158037573 * b) ** 3
  const M = (l - 0.1055613458 * a - 0.0638541728 * b) ** 3
  const S = (l - 0.0894841775 * a - 1.291485548 * b) ** 3
  return [
    4.0767416621 * L - 3.3077115913 * M + 0.2309699292 * S,
    -1.2684380046 * L + 2.6097574011 * M - 0.3413193965 * S,
    -0.0041960863 * L - 0.7034186147 * M + 1.707614701 * S,
  ]
}
const fits = rgb => rgb.every(v => v >= -1e-4 && v <= 1 + 1e-4)

// The chroma, reduced until the color fits in sRGB.
function fit(l, c, h) {
  if (fits(linear(l, c, h))) return c
  let lo = 0, hi = c
  for (let i = 0; i < 14; i++) {
    const mid = (lo + hi) / 2
    if (fits(linear(l, mid, h))) lo = mid
    else hi = mid
  }
  return lo
}
const shown = c => ({l: c.l, c: fit(c.l, c.c, c.h), h: c.h})
const css = c => {
  const s = shown(c)
  return `oklch(${s.l.toFixed(4)} ${s.c.toFixed(4)} ${s.h.toFixed(2)})`
}

// Flat-top hexagons, with one center on the point of a fan.
function snap(x, y, r) {
  const q = ((2 / 3) * x) / r
  const k = (-x / 3 + (Math.sqrt(3) / 3) * y) / r
  let rq = Math.round(q), rk = Math.round(k)
  const rs = Math.round(-q - k)
  const dq = Math.abs(rq - q), dk = Math.abs(rk - k), ds = Math.abs(rs + q + k)
  if (dq > dk && dq > ds) rq = -rk - rs
  else if (dk > ds) rk = -rq - rs
  return [r * 1.5 * rq, r * Math.sqrt(3) * (rk + rq / 2)]
}

// A value of a color moved by f: at each whole f, every value came once,
// and the value is back where it started, so a selector that ends where
// it began has no jump. The hue goes all the way around; the lightness
// and the strength go to one end, to the other, and back. With steps, f
// moves in that many steps for each whole.
function around(color, param, f, steps) {
  if (steps) f = Math.round(f * steps) / steps
  const c = {...color}
  if (param === "h") {
    c.h = (((color.h + f * 360) % 360) + 360) % 360
    // A grey has no hue to show: away from its own place, the hue brings a color.
    if (color.c < GREY && Math.abs(f) > 0.03) {
      c.c = TINT
      c.l = Math.max(color.l, TINT_LIGHT)
    }
  }
  if (param === "l") c.l = wave(color.l, DARK, LIGHT, f)
  if (param === "c") c.c = wave(fit(color.l, color.c, color.h), 0, fit(color.l, 0.37, color.h), f)
  return c
}

const inRange = c => fits(linear(c.l, c.c, c.h))

// The f closest to the given one where the value fits. A strength always
// fits: its range ends at the strongest color that fits.
function nearestFit(color, param, f, steps) {
  if (param === "c") return f
  const step = 1 / (steps || 720)
  const from = steps ? Math.round(f * steps) / steps : f
  const ok = x => inRange(around(color, param, x, steps))
  for (let n = 0; n * step <= 1; n++) {
    if (ok(from + n * step)) return from + n * step
    if (ok(from - n * step)) return from - n * step
  }
  return 0
}

function wave(now, lo, hi, f) {
  const span = hi - lo
  if (span <= 0) return lo
  const u = clamp(now, lo, hi) - lo + f * 2 * span
  const m = ((u % (2 * span)) + 2 * span) % (2 * span)
  return lo + (m <= span ? m : 2 * span - m)
}


// A cell of the first ring. A tone, for the comparison of rules: dx and dy are -1, 0 or 1.
function compassColor(i, dx = 0, dy = 0) {
  const {l: base, h} = FIRST_RING[i]
  if (!dx && !dy) return FIRST_RING[i]
  const l = clamp(base + dy * 0.18, 0.25, 0.95)
  return {l, c: fit(l, 0.37, h) * [0.35, 0.72, 1][dx + 1], h}
}
const compassDir = i => ({x: Math.sin((i * Math.PI) / 3), y: -Math.cos((i * Math.PI) / 3)})
const compassSector = v => ((Math.round(Math.atan2(v.x, -v.y) / (Math.PI / 3)) % 6) + 6) % 6

// From the same search as FIRST_RING.
const SEARCHED = [
  {l: 0.223, c: 0.1263, h: 45.43},
  {l: 0.1013, c: 0.0874, h: 31.92},
  {l: 0.0607, c: 0.0641, h: 20.82},
  {l: 0.0348, c: 0.0485, h: 6.8},
  {l: 0.0191, c: 0.0233, h: 4},
]
const axisMove = (step, i) => [{l: step.l}, {c: step.c}, {h: step.h}, {l: -step.l}, {c: -step.c}, {h: -step.h}][i]

// The color that direction i of a group gives. Past the searched strokes,
// each stroke moves half as far as the stroke before.
function compassNext(group, i) {
  const last = SEARCHED.length
  const step = SEARCHED[Math.min(group.level, last) - 1]
  return moveAxes(group.color, axisMove(step, i), group.level > last ? 2 ** (last - group.level) : 1)
}

// The direction of the hexagon under p, or null in the center of the group.
function compassCell(node, p) {
  const v = sub(p, node)
  return Math.hypot(...snap(v.x, v.y, CELL)) < 1 ? null : compassSector(v)
}


function mount(root) {
  let design = prefs.design || "rings"
  let form = prefs.form || "smooth"
  let gaps = !!prefs.gaps
  let theme = prefs.theme === "dark" ? "dark" : "light"
  const themed = () => start().map((s, i) => (i === 0 ? {...s, l: TEXT[theme]} : s))
  const paperInk = () => (theme === "dark" ? "#fff" : "#000")
  root.innerHTML = `<div class="lanes__bar">
    <span class="lanes__settings"></span>
    <span>ink <span class="lanes__now"></span></span>
    <button class="lanes__reset">reset</button>
    <span class="lanes__hint"></span>
  </div><div class="lanes__stage"><canvas></canvas><canvas></canvas></div>`
  root.dataset.theme = theme
  const [inkCanvas, canvas] = root.querySelectorAll("canvas")
  const ink = inkCanvas.getContext("2d")
  const ctx = canvas.getContext("2d")
  const layer = document.createElement("canvas")
  const lctx = layer.getContext("2d")
  let g = ctx
  const hint = root.querySelector(".lanes__hint")
  const now = root.querySelector(".lanes__now")
  const settings = root.querySelector(".lanes__settings")
  const cells = () => form === "hexagons"
  const ringSteps = () => (cells() ? RING_STEPS : 0)
  const fanSteps = () => (cells() ? STEPS : 0)

  let slots, current, picked, pickedCell, pickedWash, width, strokes, tool, past, future, selection
  let paletteChoice = PALETTES[prefs.palette?.[0]]?.palettes[prefs.palette[1]] ? prefs.palette : [0, 0]
  const colorsOf = ([f, p]) => {
    const palette = PALETTES[f].palettes[p]
    return theme === "dark" && palette.dark ? palette.dark : palette.colors
  }
  const isWash = ([f]) => PALETTES[f].transparent
  const reset = () => {
    slots = themed()
    current = 0
    picked = null
    pickedCell = null
    pickedWash = false
    width = 3
    tool = "ink"
    past = []
    future = []
    selection = new Set()
    strokes = sample()
    draw()
  }

  // A few lines of a proof, in several slots.
  function sample() {
    const line = (x0, y0, len, slot, w, wave) => {
      const points = []
      for (let x = 0; x <= len; x += 4) points.push({x: x0 + x, y: y0 + Math.sin(x / 9) * wave + Math.sin(x / 23) * 2})
      return {points, slot, color: copy(themed()[slot]), width: w}
    }
    return [
      line(40, 60, 220, 0, 3, 5),
      line(40, 100, 160, 2, 3, 4),
      line(220, 100, 120, 0, 3, 5),
      line(40, 140, 260, 3, 2, 3),
      line(60, 180, 140, 4, 4, 6),
      line(220, 180, 90, 5, 3, 4),
    ]
  }

  const colorOf = s => {
    if (s.cell) return colorsOf(s.cell.pair)[s.cell.choice]
    return s.color
  }
  const inkColor = () => {
    if (design !== "compass" || !picked) return slots[current]
    return pickedCell ? colorsOf(pickedCell.pair)[pickedCell.choice] : picked
  }

  function resize() {
    const ratio = devicePixelRatio || 1
    const box = canvas.getBoundingClientRect()
    if (box.width === 0) return
    for (const c of [inkCanvas, canvas, layer]) {
      c.width = box.width * ratio
      c.height = box.height * ratio
    }
    for (const c of [ink, ctx, lctx]) c.setTransform(ratio, 0, 0, ratio, 0, 0)
    draw()
  }

  // ── Pointer ──────────────────────────────────────────────────────────────

  let gesture = null // {id, start, at, timer, phase: "press" | "draw" | "menu", stroke, menu}

  canvas.addEventListener("pointerdown", e => {
    const finger = e.pointerType === "touch"
    if (gesture) {
      // The palm lands first: the pen takes over from a touch that did nothing yet.
      if (finger || !gesture.finger || gesture.phase !== "press") return
      clearTimeout(gesture.timer)
      gesture = null
    }
    const p = point(e)
    const sign = signOf()
    if (sign && dist(p, sign) < SIGN) return deletes()
    try { canvas.setPointerCapture(e.pointerId) } catch {}
    gesture = {id: e.pointerId, finger, start: p, at: p, phase: "press", points: [p], before: strokes.slice()}
    document.documentElement.classList.add("lanes-active")
    gesture.timer = setTimeout(() => {
      if (gesture && gesture.phase === "press") {
        gesture.phase = "menu"
        gesture.menu = {center: gesture.start, lane: null, entered: null, stack: null, trail: [gesture.start], swatch: corner(gesture.start), page: design === "compass" ? COMPASS_RING : 0}
        draw()
      }
    }, HOLD)
  })

  canvas.addEventListener("pointermove", e => {
    if (!gesture || e.pointerId !== gesture.id) return
    const p = point(e)
    gesture.at = p
    if (gesture.phase === "press" && dist(p, gesture.start) > SLOP) {
      clearTimeout(gesture.timer)
      gesture.phase = gesture.finger ? "grab" : "draw"
      if (gesture.finger) grabs(gesture, p)
      else if (tool === "eraser") erase(gesture.start, p)
      else {
        gesture.stroke = newStroke([...gesture.points, p])
        strokes.push(gesture.stroke)
      }
    } else if (gesture.phase === "draw") {
      if (tool === "eraser") erase(gesture.last, p)
      else gesture.stroke.points.push(p)
    } else if (gesture.phase === "menu") {
      navigate(gesture.menu, p)
    } else if (gesture.phase === "grab") {
      if (gesture.scrolls) window.scrollBy(0, gesture.clientY - e.clientY)
      else if (gesture.holds) moves(p.x - gesture.last.x, p.y - gesture.last.y)
    } else if (gesture.phase === "press") {
      gesture.points.push(p)
    }
    gesture.last = p
    gesture.clientY = e.clientY
    draw()
  })

  const ends = e => {
    if (!gesture || e.pointerId !== gesture.id) return
    clearTimeout(gesture.timer)
    if (gesture.phase === "menu") choose(gesture.menu)
    if (gesture.phase === "press" && e.type === "pointerup") {
      if (gesture.finger) taps(gesture.start)
      else if (tool === "eraser") erase(gesture.start, gesture.start)
      else if (tool === "ink") strokes.push(newStroke(mark(gesture.points)))
    }
    if (gesture.phase !== "menu" && changed(gesture.before)) {
      past.push(gesture.before)
      future = []
    }
    document.documentElement.classList.remove("lanes-active")
    gesture = null
    draw()
  }

  const newStroke = points => ({points, slot: current, color: copy(inkColor()), cell: design === "compass" ? pickedCell : null, wash: design === "compass" && pickedWash, width, paint: tool === "paint", cuts: []})

  // A tap, or a touch that never moved: a dot needs two points apart to draw.
  const mark = points => (points.some(q => dist(q, points[0]) > 0) ? points : [points[0], {x: points[0].x + 0.01, y: points[0].y}])

  const changed = before => before.length !== strokes.length || strokes.some((s, i) => s !== before[i])

  function undo() {
    if (!past.length) return
    selection = new Set()
    future.push(strokes)
    strokes = past.pop()
  }

  function redo() {
    if (!future.length) return
    selection = new Set()
    past.push(strokes)
    strokes = future.pop()
  }

  // iPadOS selects the text around a long touch unless the touch is stopped.
  canvas.addEventListener("touchstart", e => e.preventDefault(), {passive: false})
  canvas.addEventListener("pointerup", ends)
  canvas.addEventListener("pointercancel", ends)
  canvas.addEventListener("contextmenu", e => e.preventDefault())

  const point = e => {
    const box = canvas.getBoundingClientRect()
    return {x: e.clientX - box.left, y: e.clientY - box.top}
  }

  // ── The selection ────────────────────────────────────────────────────────

  // The stroke under a finger: the nearest line, or else the filled area
  // the finger is in.
  function strokeAt(p) {
    let best = null, nearest = TAP
    for (const s of strokes) {
      const d = s.points.reduce((m, q, i) => (i ? Math.min(m, toSegment(p, s.points[i - 1], q)) : m), dist(p, s.points[0]))
      const reach = s.paint && inOutline(p, s.points) ? Math.min(d, TAP) : d
      if (reach <= nearest && !(best && reach === nearest && s.paint)) { best = s; nearest = reach }
    }
    return best
  }

  const boundsOf = list => {
    const points = list.flatMap(s => s.points)
    return {
      left: Math.min(...points.map(q => q.x)),
      right: Math.max(...points.map(q => q.x)),
      top: Math.min(...points.map(q => q.y)),
      bottom: Math.max(...points.map(q => q.y)),
    }
  }

  const near = (a, b) =>
    a.left - GAP <= b.right && b.left - GAP <= a.right && a.top - GAP <= b.bottom && b.top - GAP <= a.bottom

  // The strokes near this one, and near those, and so on: one ink group.
  function group(first) {
    const boxes = new Map(strokes.map(s => [s, boundsOf([s])]))
    const inside = new Set([first])
    for (let grew = true; grew; ) {
      grew = false
      for (const s of strokes) {
        if (inside.has(s)) continue
        if ([...inside].some(o => near(boxes.get(s), boxes.get(o)))) { inside.add(s); grew = true }
      }
    }
    return inside
  }

  function taps(p) {
    const hit = strokeAt(p)
    selection = hit ? group(hit) : new Set()
  }

  // A finger on a stroke, or inside the selection's box, moves it. From an
  // empty place, a first move mostly up or down scrolls the page.
  function grabs(g, p) {
    const dx = p.x - g.start.x, dy = p.y - g.start.y
    const hit = strokeAt(g.start)
    const box = selection.size ? boundsOf(selected()) : null
    const inBox = box && g.start.x >= box.left - TAP && g.start.x <= box.right + TAP
      && g.start.y >= box.top - TAP && g.start.y <= box.bottom + TAP
    g.holds = !!hit || !!inBox
    if (hit && !selection.has(hit)) selection = group(hit)
    if (g.holds) moves(dx, dy)
    else if (Math.abs(dy) > UPRIGHT * Math.abs(dx)) {
      g.scrolls = true
      window.scrollBy(0, -dy)
    }
  }

  // New stroke objects, so that undo keeps the old ones where they were.
  function moves(dx, dy) {
    const by = q => ({...q, x: q.x + dx, y: q.y + dy})
    const moved = new Set()
    strokes = strokes.map(s => {
      if (!selection.has(s)) return s
      const m = {...s, points: s.points.map(by), cuts: (s.cuts || []).map(c => ({...c, a: by(c.a), b: by(c.b)}))}
      moved.add(m)
      return m
    })
    selection = moved
  }

  const selected = () => strokes.filter(s => selection.has(s))

  // The delete sign sits above the top right corner of the selection.
  function signOf() {
    const list = selected()
    if (!list.length) return null
    const box = boundsOf(list)
    return {x: box.right + BOX, y: box.top - BOX - SIGN}
  }

  function deletes() {
    past.push(strokes)
    future = []
    strokes = strokes.filter(s => !selection.has(s))
    selection = new Set()
    draw()
  }

  function drawSelection() {
    const list = selected()
    if (!list.length) return
    const box = boundsOf(list)
    ctx.save()
    ctx.strokeStyle = "#0e7490"
    ctx.lineWidth = 1
    ctx.setLineDash([4, 4])
    ctx.strokeRect(box.left - BOX, box.top - BOX, box.right - box.left + 2 * BOX, box.bottom - box.top + 2 * BOX)
    ctx.restore()
    const {x, y} = signOf()
    ctx.save()
    ctx.strokeStyle = "#e2231a"
    ctx.lineWidth = 1.5
    ctx.lineCap = "round"
    ctx.beginPath()
    ctx.moveTo(x - 5, y - 5); ctx.lineTo(x + 5, y + 5)
    ctx.moveTo(x + 5, y - 5); ctx.lineTo(x - 5, y + 5)
    ctx.stroke()
    ctx.restore()
  }

  // ── The eraser ───────────────────────────────────────────────────────────

  // The eraser is a band as wide as the width, along the finger's path. It
  // cuts each stroke it crosses and keeps the pieces outside the band, so
  // no ink stays in the band. A stroke wholly in the band goes away.
  function erase(a, b) {
    strokes = strokes.flatMap(s => cut(s, a, b))
  }

  // A filled area keeps its outline and remembers each cut.
  function cutFill(s, a, b) {
    const reach = width / 2
    if (!inOutline(a, s.points) && !inOutline(b, s.points) && !s.points.some(q => toSegment(q, a, b) < reach)) return s
    return {...s, cuts: [...s.cuts, {a, b, width}]}
  }

  function inOutline(q, points) {
    let inside = false
    points.forEach((p, i) => {
      const o = points[(i + 1) % points.length]
      if (p.y > q.y !== o.y > q.y && q.x < ((o.x - p.x) * (q.y - p.y)) / (o.y - p.y) + p.x) inside = !inside
    })
    return inside
  }

  function cut(s, a, b) {
    if (s.paint) return [cutFill(s, a, b)]
    const reach = (width + s.width) / 2
    const near = s.points.some((q, i) => i > 0 && segmentsNear(s.points[i - 1], q, a, b, reach))
    if (!near) return [s]
    const pieces = []
    let piece = []
    let hit = false
    s.points.forEach((q, i) => {
      if (i === 0) {
        if (toSegment(q, a, b) < reach) hit = true
        else piece.push(q)
        return
      }
      const from = s.points[i - 1]
      const n = Math.max(1, Math.ceil(dist(from, q) / SAMPLE))
      for (let k = 1; k <= n; k++) {
        const point = add(from, scale(sub(q, from), k / n))
        if (toSegment(point, a, b) < reach) {
          hit = true
          if (piece.length) pieces.push(piece)
          piece = []
        } else piece.push(point)
      }
    })
    if (!hit) return [s]
    if (piece.length) pieces.push(piece)
    return pieces.filter(points => length(points) >= CRUMB).map(points => ({...s, points}))
  }

  const segmentsNear = (p0, p1, a, b, reach) =>
    Math.max(Math.min(p0.x, p1.x) - Math.max(a.x, b.x), Math.min(a.x, b.x) - Math.max(p0.x, p1.x)) < reach &&
    Math.max(Math.min(p0.y, p1.y) - Math.max(a.y, b.y), Math.min(a.y, b.y) - Math.max(p0.y, p1.y)) < reach

  const length = points => points.reduce((sum, q, i) => (i ? sum + dist(points[i - 1], q) : 0), 0)

  // ── The lanes ────────────────────────────────────────────────────────────

  const free = item => !!item && item.slot !== undefined

  const valueAt = (color, param, f, steps) => around(color, param, gaps ? nearestFit(color, param, f, steps) : f, steps)

  function paint(color, param, f, steps) {
    const c = around(color, param, f, steps)
    return gaps && param !== "c" && !inRange(c) ? OUT_OF_RANGE : css(c)
  }

  // The first selector of a free lane: the hue, from the lane's color. Its
  // inner edge crosses the lane's button, where the finger enters.
  function first(center, lane, at, t = ENTER) {
    const dir = laneDir(lane)
    const base = shown(slots[itemOf(0, lane).slot])
    if (design === "rings") return {apex: add(center, scale(dir, t - APEX)), dir, param: "h", base}
    const node = add(center, scale(dir, t))
    const path = at ? [{...center, len: 0}, {...at, len: dist(center, at)}] : [{...node, len: 0}]
    return {node, axis: dir, heading: at ? unit(sub(at, center)) : dir, param: "h", base, sign: 1, path}
  }

  function navigate(menu, p) {
    menu.trail.push(p)
    if (!menu.entered) {
      const v = sub(p, menu.center)
      const r = Math.hypot(v.x, v.y)
      const flower = isFlower(menu.page)
      menu.lane = flower ? compassCell(menu.center, p) : r < DEAD ? null : laneOf(Math.atan2(v.y, v.x))
      const item = menu.lane === null ? null : itemOf(menu.page, menu.lane)
      const touched = menu.lane !== null && (!flower || Math.hypot(...snap(v.x, v.y, CELL)) < HOP + 1)
      const contact = touched && (opensRing(item) || isSwitch(item)) ? item : null
      const fresh = contact && contact !== menu.contact
      menu.contact = contact
      if (fresh && isSwitch(contact)) return flip(contact)
      if (fresh) {
        menu.center = add(p, scale(unit(v), AHEAD))
        menu.page = nextPage(item, menu.page)
        menu.contact = null
        menu.stack = null
        menu.lane = null
        return
      }
      if (item === "width" && touched) {
        menu.entered = {lane: menu.lane, at: p, base: width, width: true}
        menu.value = width
        return
      }
      menu.stack = free(item) ? [first(menu.center, menu.lane, null)] : null
      if (item && item.hue !== undefined) {
        menu.stack = null
        // A Teacher color stays a cell, so each reader's theme gives its color.
        if (r > STROKE && !PALETTES[paletteChoice[0]].palettes[paletteChoice[1]].dark) {
          menu.entered = {lane: menu.lane, at: p, compass: true}
          menu.stack = [{node: add(menu.center, scale(laneDir(menu.lane), HOP)), level: 1, pick: item.hue, color: colorsOf(paletteChoice)[item.hue]}]
          menu.value = compass(menu.stack, p)
        }
        return
      }
      if (item && item.slot !== undefined && r >= ENTER) {
        menu.entered = {lane: menu.lane, at: p, base: null}
        menu.value = null
        if (menu.stack) menu.stack = [first(menu.center, menu.lane, p)]
      }
      return
    }
    const e = menu.entered
    if (e.width) {
      menu.value = stepWidth(e.base, Math.trunc((e.at.y - p.y) / (DOUBLE / 4)))
      return
    }
    if (!menu.stack) return
    if (e.compass) {
      menu.value = compass(menu.stack, p)
      return
    }
    menu.value = design === "rings" ? rings(menu.stack, p) : turns(menu.stack, p)
    if (menu.stack.length === 1 && dist(p, e.at) < KEEP) menu.value = null
  }

  // Compass: a stroke counts past STROKE, and the next group opens on the
  // hexagon it reached. A stroke back is a stroke like the others: it takes
  // the color shown behind, so left then right lands between two colors.
  function compass(stack, p) {
    for (;;) {
      const top = stack[stack.length - 1]
      if (dist(p, top.node) <= STROKE) break
      const pick = compassSector(sub(p, top.node))
      stack.push({node: add(top.node, scale(compassDir(pick), HOP)), level: top.level + 1, pick, color: compassNext(top, pick)})
    }
    const top = stack[stack.length - 1]
    const cell = compassCell(top.node, p)
    return cell === null ? top.color : compassNext(top, cell)
  }

  // Rings: where the finger is in a ring.
  function inRing(ring, p) {
    const v = sub(p, ring.apex)
    const r = Math.hypot(v.x, v.y)
    const a = Math.atan2(cross(ring.dir, v), dot(ring.dir, v))
    return {forward: r - APEX, a, f: (a * TURNS) / (2 * Math.PI), unit: scale(v, 1 / r)}
  }

  function inside(ring, p) {
    const at = inRing(ring, p)
    return at.forward >= 0 && at.forward < DEPTH - 6 && Math.abs(at.a) <= (ring.reach || HALF)
  }

  // The ring after this one, from where the finger would leave it.
  function after(ring, at) {
    const dir = turned(ring.dir, at.a)
    const exit = add(ring.apex, scale(dir, APEX + DEPTH))
    return {apex: sub(exit, scale(dir, APEX)), dir, param: next(ring.param), base: valueAt(ring.base, ring.param, at.f, ringSteps())}
  }

  // Out of a ring keeps its value and opens the next. Back through the
  // inner edge of a ring, into the ring before it, takes that one up again;
  // where two rings cross, the newer one wins.
  function rings(stack, p) {
    for (;;) {
      const ring = stack[stack.length - 1]
      const at = inRing(ring, p)
      // A ring grows to the side as the finger goes there.
      ring.reach = Math.max(ring.reach || HALF, Math.min(Math.PI, Math.abs(at.a) + HALF / 2))
      if (at.forward > DEPTH) stack.push(after(ring, at))
      else if (stack.length > 1 && at.forward < 0 && inside(stack[stack.length - 2], p)) stack.pop()
      else return at.forward < 0 ? ring.base : valueAt(ring.base, ring.param, at.f, ringSteps())
    }
  }

  // Turns: the value at a place in a fan. The distance from the fan's point
  // moves the value; a turn to the left lowers it, to the right raises it.
  function inFan(fan, p) {
    let v = sub(p, fan.node)
    if (cells()) {
      const x = dot(v, fan.axis), y = dot(v, right(fan.axis))
      const [sx, sy] = snap(x, y, HEX)
      v = add(scale(fan.axis, sx), scale(right(fan.axis), sy))
    }
    const d = Math.max(0, Math.hypot(...Object.values(add(v, scale(fan.axis, BACK)))) - BACK - SAFE)
    return (fan.sign * d) / FULL[fan.param]
  }

  // The corner of a turn: the point of the path between a and p farthest
  // from the straight line between them.
  function cornerOf(path, a, p) {
    const chord = sub(p, a)
    const n = Math.hypot(chord.x, chord.y) || 1
    let best = a, far = -1
    for (const q of path) {
      if (q.len < a.len) continue
      const off = Math.abs(cross(chord, sub(q, a))) / n
      if (off > far) { far = off; best = q }
    }
    return {x: best.x, y: best.y}
  }

  // The point of the path a length back from its end.
  function back(path, length) {
    const target = path[path.length - 1].len - length
    for (let i = path.length - 1; i >= 0; i--) if (path[i].len <= target) return path[i]
    return path[0]
  }

  // The finger's direction, over a window of the path, against the heading
  // of the fan. A sharp angle is a turn: the corner keeps the value, and a
  // new fan opens there. The heading follows only a direction close to it,
  // so a hook or a turn does not move it. Back to the point of a fan, or behind it, closes it, and the fan before
  // it goes on from there.
  function turns(stack, p) {
    let fan = stack[stack.length - 1]
    const behind = dist(p, sub(fan.node, scale(fan.axis, BACK))) < BACK - 4
    if (stack.length > 1 && (behind || dist(p, fan.node) < HOME)) {
      stack.pop()
      fan = stack[stack.length - 1]
      fan.path = [{...p, len: 0}]
      return valueAt(fan.base, fan.param, inFan(fan, p), fanSteps())
    }
    const end = fan.path[fan.path.length - 1]
    const step = dist(end, p)
    fan.path.push({...p, len: end.len + step})
    fan.reach = Math.max(fan.reach || 0, dist(fan.node, p) + 40)
    const b = back(fan.path, WINDOW)
    const recent = sub(p, b)
    const n = Math.hypot(recent.x, recent.y)
    if (end.len + step >= WINDOW && n > WINDOW / 2) {
      const dir = scale(recent, 1 / n)
      const angle = Math.atan2(cross(fan.heading, dir), dot(fan.heading, dir))
      const size = Math.abs(angle)
      if (size > SHARP && size < REVERSE) {
        const corner = cornerOf(fan.path, back(fan.path, 2 * WINDOW), p)
        const out = dist(p, corner) > 1 ? unit(sub(p, corner)) : dir
        const fresh = {
          node: corner,
          axis: out,
          heading: out,
          param: next(fan.param),
          base: valueAt(fan.base, fan.param, inFan(fan, corner), fanSteps()),
          sign: angle > 0 ? 1 : -1,
          path: [{...corner, len: 0}, {...p, len: dist(corner, p)}],
        }
        stack.push(fresh)
        return valueAt(fresh.base, fresh.param, inFan(fresh, p), fanSteps())
      }
      if (size < SHARP / 2) fan.heading = unit(add(scale(fan.heading, 1 - Math.min(1, step / EASE)), scale(dir, Math.min(1, step / EASE))))
    }
    return valueAt(fan.base, fan.param, inFan(fan, p), fanSteps())
  }

  function act(name) {
    if (name === "pen") tool = "ink"
    else if (name === "paint" || name === "eraser") tool = name
    else if (name === "undo") undo()
    else if (name === "redo") redo()
  }

  function flip(item) {
    if (item === "theme") {
      const before = theme
      theme = theme === "dark" ? "light" : "dark"
      root.dataset.theme = theme
      if (slots[0].l === TEXT[before]) slots[0] = {...slots[0], l: TEXT[theme]}
      remember({theme})
    } else if (item === "gaps") {
      gaps = !gaps
      remember({gaps})
    } else if (item === "form") {
      form = form === "smooth" ? "hexagons" : "smooth"
      remember({form})
    } else {
      hand = hand === "right" ? "left" : "right"
      remember({hand})
    }
  }

  function pick(color, cell, wash) {
    picked = color
    pickedCell = cell
    pickedWash = wash
    if (tool === "eraser") tool = "ink"
  }

  function choosePalette(pair) {
    paletteChoice = pair
    remember({palette: pair})
  }

  // A cell of a palette with a light and a dark ring keeps its place, so a
  // stroke follows the theme.
  function pickCell(pair, choice) {
    choosePalette(pair)
    const palette = PALETTES[pair[0]].palettes[pair[1]]
    pick(colorsOf(pair)[choice], palette.dark ? {pair, choice} : null, isWash(pair))
  }

  // The lift: in a lane, it chooses the lane. In a selector, it keeps the
  // color the finger reached, and the lane keeps it for the next time.
  function choose(menu) {
    if (menu.entered) {
      const e = menu.entered
      if (e.width) { width = menu.value; return }
      if (e.compass) { pick(shown(menu.value), null, isWash(paletteChoice)); return }
      const slot = itemOf(0, e.lane).slot
      current = slot
      if (tool === "eraser") tool = "ink"
      if (menu.stack && menu.value) slots[slot] = {...slots[slot], ...shown(menu.value)}
      return
    }
    if (menu.lane === null) {
      if (menu.page >= COLORS_PAGE) choosePalette(pairOfPage(menu.page))
      return
    }
    const item = itemOf(menu.page, menu.lane)
    if (!item || opensRing(item) || isSwitch(item)) return
    if (item.choice !== undefined) pickCell(item.palette, item.choice)
    else if (item.hue !== undefined) pickCell(paletteChoice, item.hue)
    else if (item.selector) { design = item.selector; remember({design}) }
    else if (item.slot !== undefined) {
      current = item.slot
      if (tool === "eraser") tool = "ink"
    } else act(item)
  }

  // ── Drawing ──────────────────────────────────────────────────────────────

  function draw() {
    const box = canvas.getBoundingClientRect()
    ink.clearRect(0, 0, box.width, box.height)
    ink.fillStyle = theme === "dark" ? "#3a3a3f" : "#d9d9d9"
    for (let x = 12; x < box.width; x += 24) for (let y = 12; y < box.height; y += 24) ink.fillRect(x, y, 1, 1)
    ink.lineCap = "round"
    ink.lineJoin = "round"
    strokes.filter(s => s.paint).forEach(fill)
    const line = (surface, s) => {
      surface.strokeStyle = css(colorOf(s))
      surface.lineWidth = s.width
      surface.beginPath()
      s.points.forEach((p, i) => (i ? surface.lineTo(p.x, p.y) : surface.moveTo(p.x, p.y)))
      surface.stroke()
    }
    strokes.filter(s => !s.paint).forEach(s => {
      if (!s.wash) return line(ink, s)
      clearLayer()
      lctx.lineCap = "round"
      lctx.lineJoin = "round"
      line(lctx, s)
      layDown(true)
    })
    const menu = gesture && gesture.phase === "menu" ? gesture.menu : null
    ctx.clearRect(0, 0, box.width, box.height)
    drawSelection()
    if (menu) drawMenu(menu)
    else if (gesture && !gesture.finger && tool === "eraser") {
      ctx.beginPath()
      ctx.arc(gesture.at.x, gesture.at.y, Math.max(width / 2, 3), 0, 2 * Math.PI)
      ctx.lineWidth = 1
      ctx.strokeStyle = paperInk()
      ctx.stroke()
    }
    showSettings()
    now.innerHTML = `<span style="display:inline-block;width:0.8em;height:0.8em;border-radius:50%;vertical-align:-0.1em;background:${tool === "eraser" ? "#fff;box-shadow:inset 0 0 0 1px #000" : css(inkColor())}"></span> ${tool === "eraser" ? "eraser" : (design === "compass" ? PALETTES[paletteChoice[0]].palettes[paletteChoice[1]].name : slots[current].name) + (tool === "paint" ? " paint" : "")}, width ${width}`
    hint.textContent = !menu
      ? "hold still, then move · drag to draw"
      : !menu.entered
        ? (menu.page === COMPASS_RING ? "move into a hue" : menu.page > 0 ? "move to a hexagon, then lift" : "move into a lane")
        : menu.entered.width
          ? "up is wider, down is thinner"
        : design === "rings"
          ? "the angle picks; go on out to keep it"
          : design === "compass"
            ? "one stroke for the hue, one for the tone, more for finer steps"
            : "go out to change; turn sharply to keep it"
  }

  // A filled area, on the layer first, so a cut removes only this area.
  function clearLayer() {
    lctx.save()
    lctx.setTransform(1, 0, 0, 1, 0, 0)
    lctx.clearRect(0, 0, layer.width, layer.height)
    lctx.restore()
  }

  // A watercolor stroke is drawn whole, then laid down, so it stays even where
  // it crosses itself. Two strokes that overlap get deeper.
  function layDown(wash) {
    ink.save()
    ink.setTransform(1, 0, 0, 1, 0, 0)
    if (wash) {
      ink.globalAlpha = WASH
      ink.globalCompositeOperation = theme === "dark" ? "screen" : "multiply"
    }
    ink.drawImage(layer, 0, 0)
    ink.restore()
  }

  function fill(s) {
    clearLayer()
    lctx.fillStyle = css(colorOf(s))
    lctx.beginPath()
    s.points.forEach((p, i) => (i ? lctx.lineTo(p.x, p.y) : lctx.moveTo(p.x, p.y)))
    lctx.closePath()
    lctx.fill()
    lctx.globalCompositeOperation = "destination-out"
    lctx.lineCap = "round"
    s.cuts.forEach(c => {
      lctx.lineWidth = c.width
      lctx.beginPath()
      lctx.moveTo(c.a.x, c.a.y)
      lctx.lineTo(c.b.x + 0.01, c.b.y)
      lctx.stroke()
    })
    lctx.globalCompositeOperation = "source-over"
    layDown(s.wash)
  }

  // The settings in the bar, each with its icon from the rings.
  let settingsKey = ""
  function showSettings() {
    const list = [design, ...(design === "compass" ? [] : [form, ...(gaps ? ["gaps"] : [])]), hand, theme]
    const key = list.join()
    if (key === settingsKey) return
    settingsKey = key
    settings.replaceChildren(...list.map(chip))
  }

  function chip(name) {
    const ratio = devicePixelRatio || 1
    const picture = document.createElement("canvas")
    picture.width = picture.height = 20 * ratio
    picture.style.width = picture.style.height = "20px"
    g = picture.getContext("2d")
    g.setTransform(ratio, 0, 0, ratio, 0, 0)
    icon(name, 10, 10, paperInk())
    g = ctx
    const span = document.createElement("span")
    span.className = "lanes__chip"
    span.append(picture, LABELS[name])
    return span
  }

  function disc(x, y, r, fill, ring) {
    g.beginPath()
    g.arc(x, y, r, 0, 2 * Math.PI)
    g.fillStyle = fill
    g.fill()
    if (ring) { g.lineWidth = 2; g.strokeStyle = ring; g.stroke() }
  }

  function hexagon(c, r, angle, fill, ring) {
    g.beginPath()
    for (let i = 0; i < 6; i++) {
      const a = angle + (i * Math.PI) / 3
      const x = c.x + Math.cos(a) * r, y = c.y + Math.sin(a) * r
      i ? g.lineTo(x, y) : g.moveTo(x, y)
    }
    g.closePath()
    g.fillStyle = fill
    g.fill()
    if (ring) { g.lineWidth = 2; g.strokeStyle = ring; g.stroke() }
  }

  // A hue of the first ring under Compass. It overlaps its neighbor by a
  // fraction of a degree, so no seam shows the drawing.
  function wedge(c, angle, fill, ring) {
    const half = Math.PI / LANES + 0.01
    g.beginPath()
    g.arc(c.x, c.y, WEDGE.outer, angle - half, angle + half)
    g.arc(c.x, c.y, WEDGE.inner, angle + half, angle - half, true)
    g.closePath()
    g.fillStyle = fill
    g.fill()
    if (ring) { g.lineWidth = 2; g.strokeStyle = ring; g.stroke() }
  }

  function label(x, y, text) {
    g.font = "12px ui-monospace, monospace"
    g.fillStyle = theme === "dark" ? "#a8a8a8" : "#6b6b6b"
    g.textAlign = "center"
    g.fillText(text, x, y)
  }

  function lookOf(item) {
    const cell = (color, name) => ({name, fill: css(color), ink: inkOn(color)})
    if (item === "palette") return {name: PALETTES[paletteChoice[0]].palettes[paletteChoice[1]].symbol}
    if (item.family !== undefined) return cell(PALETTES[item.family].color, PALETTES[item.family].symbol)
    if (item.choice !== undefined) return cell(colorsOf(item.palette)[item.choice], "")
    if (isPaletteItem(item)) {
      const palette = PALETTES[item.palette[0]].palettes[item.palette[1]]
      return cell(palette.colors[0], palette.symbol)
    }
    if (item === "hand") return {name: hand}
    if (item === "form") return {name: form}
    if (item === "theme") return theme === "dark" ? {name: "dark", fill: "#000", ink: "#fff"} : {name: "light"}
    const name = item.selector || item
    const chosen = item === "gaps" ? gaps : item.selector === design
    if (chosen) return {name, fill: "#000", ink: "#fff"}
    return {
      name,
      active: item === (tool === "ink" ? "pen" : tool),
      idle: (item === "undo" && !past.length) || (item === "redo" && !future.length),
    }
  }

  function drawMenu(menu) {
    const c = menu.center
    const e = menu.entered
    ctx.save()
    ctx.globalAlpha = e ? 0.3 : 1
    const flower = isFlower(menu.page)
    const size = RINGS[menu.page].length
    if (flower) hexagon(c, CELL + 0.4, 0, "#f4f2ec", "#d9d9d9")
    for (let i = 0; i < size; i++) {
      const on = menu.lane === i
      const item = itemOf(menu.page, i)
      if (!item) continue
      if (item.hue !== undefined) {
        ctx.save()
        if (isWash(paletteChoice)) ctx.globalAlpha *= WASH
        wedge(c, laneAngle(i), css(colorsOf(paletteChoice)[item.hue]), on ? "#000" : null)
        ctx.restore()
      } else if (item.slot !== undefined) {
        wedge(c, laneAngle(i), css(slots[item.slot]), on || (tool !== "eraser" && item.slot === current) ? "#000" : null)
      } else {
        const at = add(c, flower ? scale(compassDir(i), HOP) : scale(laneDir(i), WEDGE_MID))
        const look = lookOf(item)
        ctx.save()
        if (look.idle) ctx.globalAlpha *= 0.35
        if (flower) hexagon(at, CELL + 0.4, 0, look.fill || "#fff", on || look.active ? "#000" : "#d9d9d9")
        else wedge(c, laneAngle(i), "#ece9e2", on ? "#000" : null)
        if (look.name) icon(look.name, at.x, at.y, look.ink || "#000")
        ctx.restore()
      }
    }
    if (!flower) hexagon(c, 18.5, 0, css(inkColor()))
    else if (menu.lane !== null && itemOf(menu.page, menu.lane)) hexagon(add(c, scale(compassDir(menu.lane), HOP)), CELL, 0, "transparent", "#000")
    ctx.restore()
    if (menu.stack) drawSelectors(menu.stack, gesture.at, !!e)
    // The path of the hand: the branch of the tree it drew.
    ctx.strokeStyle = "rgba(226,35,26,0.55)"
    ctx.lineWidth = 1.5
    ctx.beginPath()
    menu.trail.forEach((p, i) => (i ? ctx.lineTo(p.x, p.y) : ctx.moveTo(p.x, p.y)))
    ctx.stroke()
    if (!e) return
    if (e.width) return drawWidth(menu.value)
    if (!menu.stack) return label(e.at.x, e.at.y - 28, "follows the theme")
    drawSwatch(menu.value || slots[itemOf(0, e.lane).slot])
  }

  // The selectors passed, faint, and the one under the finger. A ring also
  // shows a piece of the next one, where the finger would leave it; a fan
  // shows the next one only at a turn.
  function drawSelectors(stack, p, entered) {
    if (design === "compass") return entered && drawCompass(stack, p)
    const last = stack[stack.length - 1]
    const one = design === "rings" ? drawRing : drawFan
    faded(0.3, () => stack.slice(0, -1).forEach(x => one(x)))
    one(last)
    if (entered && design === "rings") drawRing(after(last, inRing(last, p)), PEEK)
  }

  // Seven glued hexagons, with the one under the finger outlined. They
  // overlap by a fraction of a pixel, so no seam shows the drawing.
  function drawCompass(stack, p) {
    const top = stack[stack.length - 1]
    const at = i => add(top.node, scale(compassDir(i), HOP))
    hexagon(top.node, CELL + 0.4, 0, css(top.color))
    for (let i = 0; i < 6; i++) hexagon(at(i), CELL + 0.4, 0, css(compassNext(top, i)))
    const cell = compassCell(top.node, p)
    hexagon(cell === null ? top.node : at(cell), CELL - 1, 0, "transparent", "#000")
  }

  // Drawn whole on a layer, then laid down faint, so the slices of a
  // selector do not show their seams.
  function faded(alpha, fn) {
    lctx.save()
    lctx.setTransform(1, 0, 0, 1, 0, 0)
    lctx.clearRect(0, 0, layer.width, layer.height)
    lctx.restore()
    g = lctx
    fn()
    g = ctx
    ctx.save()
    ctx.setTransform(1, 0, 0, 1, 0, 0)
    ctx.globalAlpha = alpha
    ctx.drawImage(layer, 0, 0)
    ctx.restore()
  }

  function drawRing(ring, peek) {
    const base = Math.atan2(ring.dir.y, ring.dir.x)
    const reach = peek || ring.reach || HALF
    const per = (2 * Math.PI) / TURNS
    if (cells()) {
      const mid = APEX + DEPTH / 2
      const step = per / RING_STEPS
      const size = Math.min(DEPTH / 2 - 4, (mid * step) / 2 - 1)
      const far = Math.floor(reach / step + 1e-9)
      // A full circle holds each step once: the two ends meet at the back.
      const near = Math.abs(far * step - Math.PI) < 1e-6 ? far - 1 : far
      for (let k = -near; k <= far; k++) {
        const a = base + k * step
        hexagon(add(ring.apex, {x: Math.cos(a) * mid, y: Math.sin(a) * mid}), size, a, paint(ring.base, ring.param, k / RING_STEPS, RING_STEPS))
      }
    } else {
      const slices = Math.ceil(48 * reach)
      for (let i = 0; i < slices; i++) {
        const a0 = -reach + (2 * reach * i) / slices, a1 = -reach + (2 * reach * (i + 1)) / slices
        g.beginPath()
        g.arc(ring.apex.x, ring.apex.y, APEX + DEPTH, base + a0, base + a1 + 0.01)
        g.arc(ring.apex.x, ring.apex.y, APEX, base + a1 + 0.01, base + a0, true)
        g.closePath()
        g.fillStyle = paint(ring.base, ring.param, ((a0 + a1) / 2) / per, 0)
        g.fill()
      }
    }
    const a = base - reach - 0.12
    label(ring.apex.x + Math.cos(a) * (APEX + DEPTH / 2), ring.apex.y + Math.sin(a) * (APEX + DEPTH / 2) + 4, NAMES[ring.param])
  }

  // A fan from the point of a turn, in arcs of color: each arc is one
  // distance, so one value. Its apex is behind the point, so the fan is
  // already wide where it starts.
  function drawFan(fan) {
    const reach = Math.max(SAFE + FULL[fan.param], fan.reach || 0)
    const angle = Math.atan2(fan.axis.y, fan.axis.x)
    const n = fan.node
    const apex = sub(n, scale(fan.axis, BACK))
    if (cells()) {
      const side = right(fan.axis)
      const rows = Math.ceil((BACK + reach) / HEX)
      for (let q = -2; q <= rows; q++) {
        for (let k = -rows; k <= rows; k++) {
          const x = HEX * 1.5 * q, y = HEX * Math.sqrt(3) * (k + q / 2)
          const r = Math.hypot(x + BACK, y)
          if (r < BACK - HEX / 2 || r > BACK + reach || Math.abs(Math.atan2(y, x + BACK)) > FAN) continue
          const c = add(n, add(scale(fan.axis, x), scale(side, y)))
          hexagon(c, HEX - 1, angle, paint(fan.base, fan.param, inFan(fan, c), STEPS))
        }
      }
    } else {
      const band = 4
      for (let r = BACK; r < BACK + reach; r += band) {
        g.beginPath()
        g.arc(apex.x, apex.y, r + band + 0.6, angle - FAN, angle + FAN)
        g.arc(apex.x, apex.y, r, angle + FAN, angle - FAN, true)
        g.closePath()
        g.fillStyle = paint(fan.base, fan.param, inFan(fan, add(apex, scale(fan.axis, r + band / 2))), 0)
        g.fill()
      }
    }
    const end = add(n, scale(fan.axis, reach + 16))
    label(end.x, end.y + 4, `${NAMES[fan.param]} ${fan.sign > 0 ? "+" : "−"}`)
  }

  function icon(name, x, y, ink = "#000") {
    g.save()
    g.translate(x, y)
    g.fillStyle = g.strokeStyle = ink
    g.lineWidth = 1.5
    g.lineCap = "round"
    if (SYMBOLS[name]) {
      const shape = new Path2D(SYMBOLS[name].d)
      if (SYMBOLS[name].line) g.stroke(shape)
      else g.fill(shape, "evenodd")
    } else if (name === "color") {
      g.lineWidth = 3
      g.beginPath(); g.arc(0, 0, 6, 0, 2 * Math.PI); g.stroke()
    } else if (name === "rings") {
      g.lineWidth = 4
      g.lineCap = "butt"
      g.beginPath(); g.arc(0, 8, 11, -Math.PI * 0.85, -Math.PI * 0.15); g.stroke()
    } else if (name === "turns") {
      g.beginPath(); g.moveTo(0, 8); g.arc(0, 8, 15, -Math.PI * 0.72, -Math.PI * 0.28); g.closePath(); g.fill()
    } else if (name === "compass") {
      for (let i = 0; i < 6; i++) {
        const d = compassDir(i)
        g.beginPath(); g.moveTo(d.x * 3, d.y * 3); g.lineTo(d.x * 8, d.y * 8); g.stroke()
      }
    } else if (name === "light" || name === "dark") {
      g.beginPath(); g.arc(0, 0, 7, 0, 2 * Math.PI); g.stroke()
      g.beginPath(); g.arc(0, 0, 7, -Math.PI / 2, Math.PI / 2); g.closePath(); g.fill()
    } else if (name === "gaps") {
      g.lineWidth = 3
      g.beginPath(); g.arc(0, 0, 6, -Math.PI * 0.2, Math.PI * 1.2); g.stroke()
    } else if (name === "smooth") {
      g.beginPath(); g.arc(0, 0, 6.5, 0, 2 * Math.PI); g.fill()
    } else if (name === "hexagons") {
      g.beginPath()
      for (let i = 0; i < 6; i++) g.lineTo(Math.cos((i * Math.PI) / 3) * 7.5, Math.sin((i * Math.PI) / 3) * 7.5)
      g.closePath(); g.stroke()
    } else if (name === "right" || name === "left") {
      g.font = "13px ui-monospace, monospace"
      g.textAlign = "center"
      g.textBaseline = "middle"
      g.fillText(name === "right" ? "R" : "L", 0, 1)
    } else if (name === "more") {
      for (let i = 0; i < 8; i++) {
        const a = (i * Math.PI) / 4
        g.beginPath(); g.arc(Math.cos(a) * 7, Math.sin(a) * 7, 1.9, 0, 2 * Math.PI); g.fill()
      }
    } else if (name === "width") {
      g.lineWidth = Math.min(width, 10)
      g.beginPath(); g.moveTo(-7, 0); g.lineTo(7, 0); g.stroke()
    } else if (name === "pen") {
      g.rotate(-Math.PI / 4)
      g.fillRect(-8, -2.5, 11, 5)
      g.beginPath(); g.moveTo(4, -2.5); g.lineTo(9, 0); g.lineTo(4, 2.5); g.closePath(); g.fill()
    } else if (name === "paint") {
      g.rotate(-Math.PI / 4)
      g.fillRect(-9, -1.25, 9, 2.5)
      g.beginPath(); g.arc(4, 0, 5, 0, 2 * Math.PI); g.fill()
    } else if (name === "eraser") {
      g.rotate(-Math.PI / 4)
      g.fillRect(-7, -4, 7, 8)
      g.strokeRect(-7, -4, 14, 8)
    } else {
      if (name === "redo") g.scale(-1, 1)
      g.beginPath(); g.arc(0, 1, 6, -Math.PI * 0.9, Math.PI * 0.35); g.stroke()
      g.beginPath(); g.moveTo(-9.5, -3.5); g.lineTo(-2.5, -4); g.lineTo(-6, 2.5); g.closePath(); g.fill()
    }
    g.restore()
  }

  // The width's preview stays in the top corner of the stage away from the
  // hand: top left for a right hand, top right for a left hand. It grows
  // from its corner to hold the line.
  function drawWidth(value) {
    const box = canvas.getBoundingClientRect()
    const w = Math.max(GAUGE.w, value + 60)
    const h = Math.max(GAUGE.h, value + 44)
    const x = hand === "right" ? GAUGE.margin : box.width - w - GAUGE.margin
    const y = GAUGE.margin
    const mid = y + (h - 18) / 2 + 2
    ctx.fillStyle = "#fff"
    ctx.strokeStyle = "#d9d9d9"
    ctx.lineWidth = 1
    ctx.beginPath()
    ctx.roundRect(x, y, w, h, 8)
    ctx.fill()
    ctx.stroke()
    ctx.strokeStyle = "#000"
    ctx.lineWidth = value
    ctx.lineCap = "round"
    const inset = 22 + value / 2
    ctx.beginPath(); ctx.moveTo(x + Math.min(inset, w / 2), mid); ctx.lineTo(x + Math.max(w - inset, w / 2), mid); ctx.stroke()
    ctx.font = "12px ui-monospace, monospace"
    ctx.fillStyle = "#000"
    ctx.textAlign = "center"
    ctx.fillText(`width ${value}`, x + w / 2, y + h - 10)
  }

  // The place of the color's preview, fixed while the lanes are open: far
  // from the center, on the side away from the hand, up or down where the
  // stage has room.
  function corner(center) {
    const box = canvas.getBoundingClientRect()
    const x = center.x + (hand === "right" ? -SWATCH.x : SWATCH.x)
    const y = center.y + (center.y > box.height / 2 ? -SWATCH.y : SWATCH.y)
    return {x: clamp(x, 38, box.width - 90), y: clamp(y, 30, box.height - 30)}
  }

  // The color, and a short line of ink in it.
  function drawSwatch(color) {
    const {x, y} = gesture.menu.swatch
    ctx.fillStyle = "rgba(255,255,255,0.92)"
    ctx.beginPath()
    ctx.roundRect(x - 30, y - 22, 120, 44, 22)
    ctx.fill()
    disc(x - 8, y, 16, css(color), "#fff")
    ctx.strokeStyle = css(color)
    ctx.lineWidth = width
    ctx.lineCap = "round"
    ctx.beginPath(); ctx.moveTo(x + 22, y + 4); ctx.quadraticCurveTo(x + 45, y - 10, x + 74, y + 2); ctx.stroke()
  }

  // ── The bar ──────────────────────────────────────────────────────────────

  root.querySelector(".lanes__reset").addEventListener("click", reset)
  new ResizeObserver(resize).observe(canvas)
  reset()
  resize()
}

// ── Rules for the six colors of a Compass group ─────────────────────────────

const toLab = c => ({l: c.l, a: c.c * Math.cos((c.h * Math.PI) / 180), b: c.c * Math.sin((c.h * Math.PI) / 180)})
const fromLab = q => {
  const l = clamp(q.l, 0.12, 0.98)
  const h = ((Math.atan2(q.b, q.a) * 180) / Math.PI + 360) % 360
  return {l, c: fit(l, clamp(Math.hypot(q.a, q.b), 0, 0.37), h), h}
}
function moveAxes(color, move, k) {
  const l = clamp(color.l + (move.l || 0) * k, 0.12, 0.98)
  const h = (color.h + (move.h || 0) * k + 360) % 360
  return {l, c: fit(l, clamp(color.c + (move.c || 0) * k, 0, 0.37), h), h}
}
function moveLab(color, move, k) {
  const q = toLab(color)
  return fromLab({l: q.l + (move.l || 0) * k, a: q.a + (move.a || 0) * k, b: q.b + (move.b || 0) * k})
}
function halfway(color, target) {
  const p = toLab(color), q = toLab(target)
  return fromLab({l: mix(p.l, q.l, 0.5), a: mix(p.a, q.a, 0.5), b: mix(p.b, q.b, 0.5)})
}
const SMALL = [{l: 0.05}, {c: 0.03}, {h: 15}, {l: -0.05}, {c: -0.03}, {h: -15}]
const OPPONENT = [{l: 0.18}, {a: 0.08}, {b: 0.08}, {l: -0.18}, {a: -0.08}, {b: -0.08}]
const anchors = c => [
  {l: 0.98, c: 0, h: c.h},
  {l: c.l, c: fit(c.l, 0.37, c.h), h: c.h},
  {l: c.l, c: c.c, h: c.h + 60},
  {l: 0.12, c: 0, h: c.h},
  {l: c.l, c: 0, h: c.h},
  {l: c.l, c: c.c, h: c.h - 60},
]

const RULES = [
  {name: "Searched steps", text: "The rule of Compass. The same pairs of moves as Halved axes, with a step for each stroke that a search found: lightness 0.22, 0.10, 0.06, 0.04, 0.02; strength 0.13, 0.09, 0.06, 0.05, 0.02; hue 45°, 32°, 21°, 7°, 4°.", next: (c, i, d) => compassNext({level: d, color: c}, i)},
  {name: "Tones then halves", text: "The first stroke of this rule gives the six fixed tones of the hue. Then each stroke follows Halved axes.", next: (c, i, d, hue) => (d === 1 ? compassColor(hue, ...SHADES[i]) : moveAxes(c, FINE[i], 2 ** (1 - d)))},
  {name: "Halved axes", text: "Each pair of opposite cells moves one value: up and down the lightness, upper right and lower left the strength, lower right and upper left the hue. Each stroke moves half as far.", next: (c, i, d) => moveAxes(c, FINE[i], 2 ** -d)},
  {name: "Small fixed axes", text: "The same pairs, with one small step that never changes: 0.05 of lightness, 0.03 of strength, 15° of hue.", next: (c, i) => moveAxes(c, SMALL[i], 1)},
  {name: "Golden axes", text: "The same pairs, but each stroke moves 0.618 as far as the stroke before. Steps shrink more slowly than with halves, and a zigzag does not fall on a color it had.", next: (c, i, d) => moveAxes(c, FINE[i], 0.618 ** d)},
  {name: "Opponent colors", text: "Each pair moves one axis of Oklab: up and down the lightness, upper right redder and lower left greener, lower right yellower and upper left bluer. A direction means the same thing on every hue. Each stroke moves half as far.", next: (c, i, d) => moveLab(c, OPPONENT[i], 2 ** -d)},
  {name: "Halfway to an anchor", text: "Each cell goes halfway to a target: white, the strongest color of this hue, the hue 60° on, black, the grey of this lightness, the hue 60° back. The step gets smaller only near a target.", next: (c, i) => halfway(c, anchors(c)[i])},
  {name: "Shades only", text: "The rule of the second stroke, repeated: lighter or darker, and stronger or weaker on the sides. Each stroke moves half as far. The hue never changes.", next: (c, i, d) => moveAxes(c, {l: SHADES[i][1] * 0.18, c: SHADES[i][0] * 0.08}, 2 ** -d)},
]

const PATHS = [
  {arrows: "↖ ↙ ↖ ↙ ↖", cells: [5, 4, 5, 4, 5]},
  {arrows: "↗ ↓ ↗ ↓ ↗", cells: [1, 3, 1, 3, 1]},
  {arrows: "↘ ↖ ↘ ↖ ↘", cells: [2, 5, 2, 5, 2]},
  {arrows: "↑ ↗ ↘ ↓ ↙", cells: [0, 1, 2, 3, 4]},
]

function hexPoints(x, y, r) {
  return [0, 1, 2, 3, 4, 5].map(i => `${(x + Math.cos((i * Math.PI) / 3) * r).toFixed(2)},${(y + Math.sin((i * Math.PI) / 3) * r).toFixed(2)}`).join(" ")
}
const hexCell = (x, y, r, color, ring) => `<polygon points="${hexPoints(x, y, r)}" fill="${color}"${ring ? ' stroke="#000" stroke-width="1.6"' : ""}/>`
const valueText = c => `L ${c.l.toFixed(2)} C ${c.c.toFixed(2)} H ${Math.round(c.h)}`

function ruleGroup(rule, color, depth, chosen, hue) {
  const R = 12, far = R * Math.sqrt(3)
  const cells = [0, 1, 2, 3, 4, 5].map(i => {
    const d = compassDir(i)
    return hexCell(d.x * far, d.y * far, R + 0.3, css(rule.next(color, i, depth, hue)))
  })
  const d = compassDir(chosen)
  const outline = hexCell(d.x * far, d.y * far, R - 0.6, "none", true)
  return `<svg viewBox="-34 -38 68 76" width="68" height="76">${hexCell(0, 0, R + 0.3, css(color))}${cells.join("")}${outline}</svg>`
}

function rulePath(rule, path, start, hue) {
  let color = start
  const figures = path.cells.map((cell, n) => {
    const figure = `<figure>${ruleGroup(rule, color, n + 1, cell, hue)}<figcaption>${valueText(color)}</figcaption></figure>`
    color = rule.next(color, cell, n + 1, hue)
    return figure
  })
  const end = `<figure><svg viewBox="-34 -38 68 76" width="68" height="76">${hexCell(0, 0, 22, css(color))}</svg><figcaption>${valueText(color)}</figcaption></figure>`
  return `<div class="rules__path"><span class="rules__arrows">${path.arrows}</span><div class="rules__steps">${figures.join("")}${end}</div></div>`
}

function mountRules(root) {
  let hue = 2
  root.innerHTML = `<div class="rules__starts"></div>` + RULES.map(rule =>
    `<section class="rules__rule"><h3>${rule.name}</h3><p>${rule.text}</p><div class="rules__paths"></div><div class="reach__tiles"></div></section>`).join("")
  const starts = root.querySelector(".rules__starts")
  const sections = [...root.querySelectorAll(".rules__rule")]
  const show = () => {
    starts.innerHTML = HUES.map((_, i) => `<button data-hue="${i}" aria-label="Start from hue ${i + 1}" class="${i === hue ? "on" : ""}" style="background:${css(compassColor(i, 0, 0))}"></button>`).join("")
    const start = compassColor(hue, 0, 0)
    sections.forEach((section, i) => {
      section.querySelector(".rules__paths").innerHTML = PATHS.map(path => rulePath(RULES[i], path, start, hue)).join("")
    })
  }
  starts.addEventListener("click", e => {
    if (e.target.dataset.hue === undefined) return
    hue = Number(e.target.dataset.hue)
    show()
  })
  show()
  let at = 0
  const next = () => {
    if (at === RULES.length) return
    measure(RULES[at], sections[at].querySelector(".reach__tiles"))
    at++
    setTimeout(next)
  }
  setTimeout(next)
}

// ── How far each rule reaches ───────────────────────────────────────────────

const JND = 0.02        // Oklab distance between two colors that look different
const BLOCK = 0.04      // the size of a block of the gamut in Oklab, for the coverage
const LAB_MIN = {l: 0.12, a: -0.4, b: -0.4} // the corner of the grid
const STROKES = 5       // the longest path measured
const TOP = 3           // px of one cell of the top view
const SIDE = {hues: 60, px: 2, rowPx: 3, greyPx: 6, gap: 2}
const voxel = (q, size) => Math.floor((q.l - LAB_MIN.l) / size) * 10000 + Math.floor((q.a - LAB_MIN.a) / size) * 100 + Math.floor((q.b - LAB_MIN.b) / size)
const topCell = q => Math.floor((q.a - LAB_MIN.a) / JND) * 100 + Math.floor((q.b - LAB_MIN.b) / JND)

// The blocks of the gamut, and for each cell of the top view its lightness rows.
const sampleGamut = (() => {
  let found = null
  return () => {
    if (found) return found
    const blocks = new Set(), rows = new Map(), step = BLOCK / 3
    for (let l = LAB_MIN.l; l <= 0.98; l += step) for (let a = LAB_MIN.a; a <= 0.4; a += step) for (let b = LAB_MIN.b; b <= 0.4; b += step) {
      const c = Math.hypot(a, b), h = ((Math.atan2(b, a) * 180) / Math.PI + 360) % 360
      if (!fits(linear(l, c, h))) continue
      const q = {l, a, b}
      blocks.add(voxel(q, BLOCK))
      const key = topCell(q)
      if (!rows.has(key)) rows.set(key, new Set())
      rows.get(key).add(Math.floor((l - LAB_MIN.l) / BLOCK))
    }
    found = {blocks, rows}
    return found
  }
})()

function drawReach(canvas, top, side, greys) {
  const {rows} = sampleGamut()
  const g = canvas.getContext("2d")
  const size = 40 * TOP
  g.translate(SIDE.greyPx + SIDE.gap, 0)
  g.fillStyle = "#ece9e2"
  for (const key of rows.keys()) g.fillRect(Math.floor(key / 100) * TOP, (key % 100) * TOP, TOP, TOP)
  for (const [key, cell] of top) {
    g.globalAlpha = Math.max(0.25, Math.min(1, cell.rows.size / rows.get(key)?.size || 1))
    g.fillStyle = css(cell.color)
    g.fillRect(Math.floor(key / 100) * TOP, (key % 100) * TOP, TOP, TOP)
  }
  g.globalAlpha = 1
  const y0 = size + 6, rowsTall = Math.ceil((0.98 - LAB_MIN.l) / BLOCK)
  g.fillStyle = "#ece9e2"
  g.fillRect(0, y0, SIDE.hues * SIDE.px, rowsTall * SIDE.rowPx)
  for (const [key, color] of side) {
    g.fillStyle = css(color)
    g.fillRect(Math.floor(key / 100) * SIDE.px, y0 + (rowsTall - 1 - (key % 100)) * SIDE.rowPx, SIDE.px, SIDE.rowPx)
  }
  g.setTransform(1, 0, 0, 1, 0, 0)
  g.fillStyle = "#ece9e2"
  g.fillRect(0, y0, SIDE.greyPx, rowsTall * SIDE.rowPx)
  for (const [row, color] of greys) {
    g.fillStyle = css(color)
    g.fillRect(0, y0 + (rowsTall - 1 - row) * SIDE.rowPx, SIDE.greyPx, SIDE.rowPx)
  }
}

function reachOf(rule, onLevel, starts = HUES.map((_, hue) => compassColor(hue, 0, 0))) {
  const {blocks} = sampleGamut()
  const seen = new Set(), covered = new Set(), top = new Map(), side = new Map(), greys = new Map()
  let paths = 0
  const take = c => {
    paths++
    const q = toLab(c)
    seen.add(voxel(q, JND))
    const block = voxel(q, BLOCK)
    if (blocks.has(block)) covered.add(block)
    const key = topCell(q)
    if (!top.has(key)) top.set(key, {color: c, rows: new Set()})
    top.get(key).rows.add(Math.floor((q.l - LAB_MIN.l) / BLOCK))
    if (c.c >= GREY) {
      const place = Math.floor((c.h / 360) * SIDE.hues) * 100 + Math.floor((q.l - LAB_MIN.l) / BLOCK)
      if (!side.has(place) || side.get(place).c < c.c) side.set(place, c)
    } else {
      greys.set(Math.floor((q.l - LAB_MIN.l) / BLOCK), c)
    }
  }
  let frontier = starts.map((color, hue) => ({color, hue}))
  frontier.forEach(f => take(f.color))
  for (let n = 1; n <= STROKES; n++) {
    frontier = frontier.flatMap(f => [0, 1, 2, 3, 4, 5].map(i => ({color: rule.next(f.color, i, n, f.hue), hue: f.hue})))
    frontier.forEach(f => take(f.color))
    onLevel(n, {paths, colors: seen.size, coverage: covered.size / blocks.size, repeats: 1 - seen.size / paths}, top, side, greys)
  }
}

function measure(rule, tiles) {
  reachOf(rule, (n, score, top, side, greys) => {
    const figure = document.createElement("figure")
    const canvas = document.createElement("canvas")
    canvas.width = 40 * TOP + SIDE.greyPx + SIDE.gap
    canvas.height = 40 * TOP + 6 + Math.ceil((0.98 - LAB_MIN.l) / BLOCK) * SIDE.rowPx
    drawReach(canvas, top, side, greys)
    const percent = Math.round(score.coverage * 100)
    const caption = document.createElement("figcaption")
    caption.innerHTML = `<b>${n} stroke${n > 1 ? "s" : ""}</b><span class="reach__bar"><i style="width:${percent}%"></i></span><span>${percent}% covered</span><span>${score.colors.toLocaleString("en")} colors</span><span>${Math.round(score.repeats * 100)}% repeat</span>`
    figure.append(canvas, caption)
    tiles.append(figure)
  })
}

// ── The palettes ────────────────────────────────────────────────────────────

const SYMBOLS = {
  pencil: {d: "M4.5 -8L8 -4.5L-3 6.5L-8 8L-6.5 3ZM2 -5.5L5.5 -2L4.5 -1L1 -4.5Z"},
  bulb: {d: "M0 -8C-3.6 -8 -5.5 -5.2 -5.5 -2.6C-5.5 .4 -3 1.6 -2.6 4H2.6C3 1.6 5.5 .4 5.5 -2.6C5.5 -5.2 3.6 -8 0 -8ZM-2.4 5H2.4V6.2H-2.4ZM-1.6 7H1.6V8H-1.6Z"},
  leaf: {d: "M-7 7C-8.5 -2 -2 -8 8 -8C8 2 2 8.5 -7 7ZM-5.6 5L3.6 -4.4L4.4 -3.6L-4.8 5.8Z"},
  skyline: {d: "M-8 8V1H-4V8ZM-3 8V-2H2V8ZM3 8V3H8V8ZM-1.4 -.4H.4V1.4H-1.4ZM-1.4 3H.4V4.8H-1.4ZM4 -8A3.6 3.6 0 1 0 7.6 -3.4A2.8 2.8 0 0 1 4 -8Z"},
  fingerprint: {d: "M-6.5 3V-1A6.5 6.5 0 0 1 6.5 -1V4M-4 6.5V-1A4 4 0 0 1 4 -1V7M-1.5 8V-1A1.5 1.5 0 0 1 1.5 -1V5.5", line: true},
  brush: {d: "M7.5 -8L1.5 -.5L-1 -2.5ZM-2.2 -2.2L1 .4C.8 3.5 -2.5 6 -8 7C-6 5 -6.5 2.5 -5 -.5C-4.2 -1.8 -3 -2.4 -2.2 -2.2ZM-5 -8C-3.4 -6 -2.8 -5.2 -2.8 -4.2A2.2 2.2 0 0 1 -7.2 -4.2C-7.2 -5.2 -6.6 -6 -5 -8Z"},
  paints: {d: "M-1 -7.5C4 -8.5 8 -5 8 -.5C8 3 5 3.5 3.5 2.5C2 1.5 .5 2.5 1 4.5C1.5 6.5 -.5 7.5 -2.5 7.5C-6 7.5 -8 4 -8 0C-8 -4 -5 -6.8 -1 -7.5ZM-4 -3.9a1.4 1.4 0 1 0 .01 0ZM-.8 -6.2a1.4 1.4 0 1 0 .01 0ZM3.2 -5.2a1.4 1.4 0 1 0 .01 0ZM-5 .8a1.4 1.4 0 1 0 .01 0Z"},
  cap: {d: "M0 -5.5L8 -2L0 1.5L-8 -2ZM-4.5 .2V4C-3 6 3 6 4.5 4V.2L0 2.2ZM7 -1.4H8V4H7Z"},
  nib: {d: "M0 8L-4.5 -.5L-2 -8H2L4.5 -.5ZM-.5 -1H.5V5H-.5ZM0 -4.5a1.3 1.3 0 1 0 .01 0Z"},
  marker: {d: "M3.5 -8L8 -3.5L-1 5.5L-5.5 1ZM-5 2.5L-1.5 6L-4.5 7L-7 6.5ZM0 7H8V8.5H0Z"},
  crayon: {d: "M-3 -8H3V3L0 8L-3 3ZM-3 -4H3V-2.5H-3Z"},
  shapes: {d: "M0 -8L3.2 -2.5H-3.2ZM-4 .3a3.2 3.2 0 1 0 .01 0ZM1 .5H7V6.5H1Z"},
  bolt: {d: "M2 -8L-5 1H-.5L-2 8L5 -1.5H.5Z"},
  spiral: {d: "M-1.2 0a1.2 1.2 0 0 1 2.4 0a2.4 2.4 0 0 1 -4.8 0a3.6 3.6 0 0 1 7.2 0a4.8 4.8 0 0 1 -9.6 0a6 6 0 0 1 12 0", line: true},
  candy: {d: "M-4 0a4 3.6 0 1 0 8 0a4 3.6 0 1 0 -8 0ZM-8 -4L-4.6 0L-8 4ZM8 -4L4.6 0L8 4Z"},
  burst: {d: "M0 -8L2 -4.2L6.3 -5.4L5 -1.4L8 1.4L3.9 2.6L3.4 7L0 4.5L-3.4 7L-3.9 2.6L-8 1.4L-5 -1.4L-6.3 -5.4L-2 -4.2Z"},
  sun: {d: "M0 -3.6a3.6 3.6 0 1 0 .01 0ZM-1 -5L0 -8L1 -5ZM-1 5L0 8L1 5ZM5 -1L8 0L5 1ZM-5 -1L-8 0L-5 1ZM2.83 -4.24L5.66 -5.66L4.24 -2.83ZM-2.83 -4.24L-5.66 -5.66L-4.24 -2.83ZM2.83 4.24L5.66 5.66L4.24 2.83ZM-2.83 4.24L-5.66 5.66L-4.24 2.83Z"},
  palm: {d: "M.2 8C.8 3 1 1 .8 -2L-.6 -2C-.6 1 -1.2 4 -1.8 8ZM-.2 -2.8C-4 -7 -7 -5.5 -8 -1C-5 -3.5 -3 -3.8 -.2 -2.8ZM.2 -2.8C4 -7 7 -5.5 8 -1C5 -3.5 3 -3.8 .2 -2.8ZM0 -3.5C-1.5 -6.5 -4 -8 -6.5 -7.5C-4 -6.5 -2 -5.5 0 -3.5ZM0 -3.5C1.5 -6.5 4 -8 6.5 -7.5C4 -6.5 2 -5.5 0 -3.5Z"},
  pine: {d: "M0 -8L4 -3H2L5.5 1.5H3L7 6H1V8H-1V6H-7L-3 1.5H-5.5L-2 -3H-4Z"},
  poppy: {d: "M-2 -7.5a3.5 3.5 0 1 0 .01 0ZM-2.5 -.8H-1.5V8H-2.5ZM.5 8C1 5 3 1.5 6 -1C4 3 3 5 3 8ZM-7 8C-7 5 -6 3 -5 1C-5 4 -4.5 6 -4 8Z"},
  wave: {d: "M-8 7C-8 1 -3 -6 4 -7C7 -7.5 8 -5 7.5 -3C6.5 -5 4.5 -5 3 -3.5C1 -1.5 2 2 5 3L8 3.5V7Z"},
  cactus: {d: "M-1.6 8V-6.5a1.6 1.6 0 0 1 3.2 0V8ZM-1.6 3H-5a1.6 1.6 0 0 1 -1.6 -1.6V-2a1.2 1.2 0 0 1 2.4 0V.6H-1.6ZM1.6 1H5a1.6 1.6 0 0 0 1.6 -1.6V-4a1.2 1.2 0 0 0 -2.4 0V-1.4H1.6Z"},
  acorn: {d: "M-5.5 -2C-5.5 -5.5 5.5 -5.5 5.5 -2ZM-.6 -7.5H.6V-5H-.6ZM-4.5 -1H4.5C4.5 3 2 5.5 0 8C-2 5.5 -4.5 3 -4.5 -1Z"},
  snowflake: {d: "M0 -8V8M-6.93 -4L6.93 4M-6.93 4L6.93 -4M-2 -7L0 -5L2 -7M-2 7L0 5L2 7M5.06 -5.23L4.33 -2.5L7.06 -1.77M7.06 1.77L4.33 2.5L5.06 5.23M-5.06 5.23L-4.33 2.5L-7.06 1.77M-7.06 -1.77L-4.33 -2.5L-5.06 -5.23", line: true},
  umbrella: {d: "M-8 0C-8 -5 -4 -7.5 0 -7.5C4 -7.5 8 -5 8 0C6.5 -1.8 5 -1.8 4 0C3 -1.8 1.5 -1.8 0 0C-1.5 -1.8 -3 -1.8 -4 0C-5 -1.8 -6.5 -1.8 -8 0ZM-.7 .4H.7V5.6A1 1 0 0 0 2.7 5.6V5H4.1V5.6A2.4 2.4 0 0 1 -.7 5.6Z"},
  bricks: {d: "M-8 -7.5H-1V-3.5H-8ZM1 -7.5H8V-3.5H1ZM-8 -2.5H-5V1.5H-8ZM-4 -2.5H4V1.5H-4ZM5 -2.5H8V1.5H5ZM-8 2.5H-1V6.5H-8ZM1 2.5H8V6.5H1Z"},
  rain: {d: "M-4.5 1.5A3.3 3.3 0 0 1 -5 -5A5 5 0 0 1 3.5 -5.7A3.2 3.2 0 0 1 4.7 1.5ZM-4.5 3.5L-3 3.5L-4.5 8L-6 8ZM0 3.5L1.5 3.5L0 8L-1.5 8ZM4.5 3.5L6 3.5L4.5 8L3 8Z"},
  moon: {d: "M2 -7A7 7 0 1 0 7 3A5.5 5.5 0 0 1 2 -7ZM5.5 -7.5L6.4 -5.4L8.5 -4.5L6.4 -3.6L5.5 -1.5L4.6 -3.6L2.5 -4.5L4.6 -5.4Z"},
  bat: {d: "M0 -2L-1.2 -4.2L-1.8 -2C-3 -3.5 -6 -4.5 -8 -2.5C-6.5 -2 -6.5 0 -6 1.5C-5 0 -3.5 0 -3 2C-2 .5 -1 .5 0 3C1 .5 2 .5 3 2C3.5 0 5 0 6 1.5C6.5 0 6.5 -2 8 -2.5C6 -4.5 3 -3.5 1.8 -2L1.2 -4.2Z"},
  lamp: {d: "M-3.5 -5L-1.5 -8H1.5L3.5 -5ZM-.6 -4.4H.6V7H-.6ZM-2.5 7H2.5V8.2H-2.5ZM-7 -6.5L-5 -6L-7 -5.5ZM7 -6.5L5 -6L7 -5.5Z"},
  camera: {d: "M-8 -3.5H-3.5L-2 -6H2L3.5 -3.5H8V6H-8ZM0 -2a3 3 0 1 0 .01 0Z"},
  wheat: {d: "M-.5 -7.5H.5V8H-.5ZM-1.2 -6C-4.5 -5 -5 -3 -5 -1C-2.5 -1.5 -1.5 -3.5 -1.2 -6ZM1.2 -6C4.5 -5 5 -3 5 -1C2.5 -1.5 1.5 -3.5 1.2 -6ZM-1.2 -1.5C-4.5 -.5 -5 1.5 -5 3.5C-2.5 3 -1.5 1 -1.2 -1.5ZM1.2 -1.5C4.5 -.5 5 1.5 5 3.5C2.5 3 1.5 1 1.2 -1.5ZM-1.2 3C-4.5 4 -5 6 -5 8C-2.5 7.5 -1.5 5.5 -1.2 3ZM1.2 3C4.5 4 5 6 5 8C2.5 7.5 1.5 5.5 1.2 3Z"},
  amphora: {d: "M-2 -8H2V-6.5H1.5V-5C4 -4 6 -2 6 1C6 4.5 3 7 2 8H-2C-3 7 -6 4.5 -6 1C-6 -2 -4 -4 -1.5 -5V-6.5H-2Z"},
  graces: {d: "M-5 -7a2 2 0 1 0 .01 0ZM0 -8a2 2 0 1 0 .01 0ZM5 -7a2 2 0 1 0 .01 0ZM-7.6 8C-7.8 3 -7.6 -1.8 -5 -2.2C-3.4 -2 -2.7 -.8 -2.6 1L-3.4 8ZM-2.2 8L-1.8 -2C-1.8 -3.2 1.8 -3.2 1.8 -2L2.2 8ZM7.6 8C7.8 3 7.6 -1.8 5 -2.2C3.4 -2 2.7 -.8 2.6 1L3.4 8Z"},
  openhand: {d: "M-5.2 -4.1a.9 .9 0 0 1 1.8 0V0H-5.2ZM-3 -6.1a.9 .9 0 0 1 1.8 0V0H-3ZM-.8 -5.9a.9 .9 0 0 1 1.8 0V0H-.8ZM1.4 -4.6a.9 .9 0 0 1 1.8 0V0H1.4ZM-5.2 .4H3.2V5C3.2 7 1.5 8 -1 8C-3.5 8 -5.2 7 -5.2 5ZM3.6 1.2L6.5 -1.6C7.5 -2.5 8.8 -1.2 7.9 -.2L3.6 4.4Z"},
  scroll: {d: "M-5 -7H6.5C7.5 -7 8 -6 8 -5C8 -4.2 7.5 -3.5 6.5 -3.5H5.5V5C5.5 7 4.5 8 3 8H-6C-7 8 -8 7 -8 5.5C-8 4.5 -7.2 4 -6.5 4H-5ZM-3 -4H3V-3H-3ZM-3 -1H3V0H-3ZM-3 2H2V3H-3Z"},
  tulip: {d: "M-5 -7L-2.5 -4.5L0 -8L2.5 -4.5L5 -7V-1C5 1.5 2.5 3 0 3C-2.5 3 -5 1.5 -5 -1ZM-.5 3.5H.5V8H-.5ZM-1 8C-5 7.5 -6 5 -6 3C-3.5 3.5 -1.5 5 -1 8ZM1 8C5 7.5 6 5 6 3C3.5 3.5 1.5 5 1 8Z"},
  sprout: {d: "M-5 2H5L3.5 8H-3.5ZM-.5 -2H.5V1.7H-.5ZM-.7 -2.5C-1 -5.5 -4 -7.5 -8 -7.5C-8 -4 -5.2 -2.2 -.7 -2.5ZM.7 -2.5C1 -5.5 4 -7.5 8 -7.5C8 -4 5.2 -2.2 .7 -2.5Z"},
  boat: {d: "M-1 -8V2H-7ZM1 -5V2H6ZM-8 3.5H8L5 7.5H-5Z"},
  sunset: {d: "M-4.5 1A4.5 4.5 0 0 1 4.5 1ZM-.8 -4.8L0 -7.5L.8 -4.8ZM-4.4 -3.2L-6.8 -5L-5.4 -2.3ZM4.4 -3.2L6.8 -5L5.4 -2.3ZM-8 2.5H8V3.7H-8ZM-4 5.2H4V6.2H-4Z"},
  cloud: {d: "M-4.5 4.5A3.3 3.3 0 0 1 -5 -2A5 5 0 0 1 3.5 -2.7A3.2 3.2 0 0 1 4.7 4.5Z"},
  drop: {d: "M0 -8C4 -3 5.5 -1 5.5 1.5A5.5 5.5 0 0 1 -5.5 1.5C-5.5 -1 -4 -3 0 -8Z"},
}

const inkOn = color => (color.l > 0.62 ? "#000" : "#fff")
function symbolCell(color, symbol) {
  const shape = SYMBOLS[symbol], ink = inkOn(color)
  const paint = shape.line ? `fill="none" stroke="${ink}" stroke-width="1.6" stroke-linecap="round"` : `fill="${ink}" fill-rule="evenodd"`
  return `<svg viewBox="-19 -17 38 34" width="38" height="34"><polygon points="${hexPoints(0, 0, 18)}" fill="${css(color)}"/><path d="${shape.d}" ${paint}/></svg>`
}
const COLOR_PLACES = [0, 4, 5, 6, 7]    // the lanes of the five colors of a first ring
const SECOND_STROKE = 1                 // the level of the group that opens on a color
const PALE = "#ece9e2"

function wedgePath(lane) {
  const a = laneAngle(lane), half = Math.PI / LANES
  const at = (r, t) => `${(Math.cos(t) * r).toFixed(2)} ${(Math.sin(t) * r).toFixed(2)}`
  const {inner, outer} = WEDGE
  return `M${at(outer, a - half)}A${outer} ${outer} 0 0 1 ${at(outer, a + half)}L${at(inner, a + half)}A${inner} ${inner} 0 0 0 ${at(inner, a - half)}Z`
}

function firstRingPicture(palette, colors, transparent, size) {
  const place = lane => { const d = laneDir(lane); return `${(d.x * WEDGE_MID).toFixed(2)} ${(d.y * WEDGE_MID).toFixed(2)}` }
  const wedges = colors.map((color, i) => `<path d="${wedgePath(COLOR_PLACES[i])}" fill="${css(color)}"${transparent ? ' fill-opacity="0.45"' : ""}><title>${valueText(color)}</title></path>`).join("")
  const shape = SYMBOLS[palette.symbol]
  const paint = shape.line ? 'fill="none" stroke="#000" stroke-width="1.6" stroke-linecap="round"' : 'fill="#000" fill-rule="evenodd"'
  const tools = `<path d="${wedgePath(1)}" fill="${PALE}"/><path transform="translate(${place(1)})" d="${shape.d}" ${paint}/>`
    + `<path d="${wedgePath(2)}" fill="${PALE}"/><path transform="translate(${place(2)})" d="M-6 0H6" stroke="#000" stroke-width="2.4" stroke-linecap="round"/>`
    + `<path d="${wedgePath(3)}" fill="${PALE}"/><g transform="translate(${place(3)})" fill="#000"><circle cx="-5" r="1.6"/><circle r="1.6"/><circle cx="5" r="1.6"/></g>`
  return `<svg viewBox="-48 -48 96 96" width="${size}" height="${size}">${wedges}${tools}<polygon points="${hexPoints(0, 0, 18.5)}" fill="#f4f2ec"/></svg>`
}

function secondRingPicture(color, transparent, size) {
  const R = 12, far = R * Math.sqrt(3)
  const cells = [0, 1, 2, 3, 4, 5].map(i => {
    const d = compassDir(i)
    const next = compassNext({level: SECOND_STROKE, color}, i)
    return `<polygon points="${hexPoints(d.x * far, d.y * far, R + 0.3)}" fill="${css(next)}"><title>${valueText(next)}</title></polygon>`
  }).join("")
  const center = `<polygon points="${hexPoints(0, 0, R + 0.3)}" fill="${css(color)}"><title>${valueText(color)}</title></polygon>`
  return `<svg viewBox="-34 -38 68 76" width="${size}" height="${Math.round((size * 76) / 68)}"><g${transparent ? ' fill-opacity="0.45"' : ""}>${center}${cells}</g></svg>`
}

function ringsOf(palette, colors, transparent, background, big) {
  const style = background ? ` style="background:${background}"` : ""
  return `<div class="palettes__rings"${style}>${firstRingPicture(palette, colors, transparent, big ? 150 : 84)}${colors.map(color => secondRingPicture(color, transparent, big ? 100 : 58)).join("")}</div>`
}

const toScreen = v => (v <= 0.0031308 ? 12.92 * v : 1.055 * v ** (1 / 2.4) - 0.055)
const hexOf = c => `#${linear(c.l, fit(c.l, c.c, c.h), c.h).map(v => Math.round(toScreen(clamp(v, 0, 1)) * 255).toString(16).padStart(2, "0")).join("")}`

function colorTable(colors, transparent, heading) {
  const rows = colors.map(color => `<tr><td><span class="palettes__chip" style="background:${css(color)}${transparent ? ";opacity:.45" : ""}"></span></td><td>${hexOf(color)}</td><td>${valueText(color)}</td></tr>`).join("")
  return `<table class="palettes__colors"><caption>${heading}</caption>${rows}</table>`
}

function workPicture(work) {
  return `<figure><img src="${work.image}" alt="${work.work}, by ${work.artist}"><figcaption>${work.artist}, ${work.work}. <a href="${work.page}">Source</a> · ${work.license}</figcaption></figure>`
}

// Every width of the table on one vertical scale, the thinnest at the bottom.
// The pen's distance from the thinnest is drawn twice its length, so a label
// fits beside each step. Each bar is as long as its width, at 100% zoom.
function mountWidths(root) {
  const STEP = DOUBLE / 4, ZOOM = 2, ROW = STEP * ZOOM, BAR = 6
  const left = 64, gap = 10, right = MAX_WIDTH + gap + 64
  const height = WIDTHS.length * ROW + 8
  const octave = w => Math.log2(w) % 1 === 0
  const rows = WIDTHS.map((w, s) => {
    const y = height - 4 - s * ROW - ROW / 2
    const strong = octave(w) ? ' class="widths__octave"' : ""
    return `<g${strong}><text x="${left - gap}" y="${y + 4}" text-anchor="end">${STEP * s} px</text>`
      + `<rect x="${left}" y="${y - BAR / 2}" width="${w}" height="${BAR}"/>`
      + `<text x="${left + Math.max(w, 1) + gap}" y="${y + 4}">${w}</text></g>`
  }).join("")
  const axis = `<line x1="${left - 4}" x2="${left - 4}" y1="4" y2="${height - 4}"/>`
  root.innerHTML = `<svg width="${left + right}" height="${height}" viewBox="0 0 ${left + right} ${height}">${axis}${rows}</svg>`
}

function mountPalettes(root) {
  const card = (family, f, palette, p) => {
    const work = REFERENCES[palette.name]
    const art = work ? `<img loading="lazy" src="${work.image}" alt="${work.work}, by ${work.artist}">` : ""
    const credit = work ? `<span class="palettes__credit">${work.artist}, ${work.work}</span>` : ""
    return `<article class="palettes__card" role="button" tabindex="0" data-family="${f}" data-palette="${p}"><div class="palettes__art">${art}</div><div class="palettes__body"><header>${symbolCell(palette.colors[0], palette.symbol)}<span>${palette.name}</span></header>${ringsOf(palette, palette.colors, family.transparent)}${palette.dark ? ringsOf(palette, palette.dark, false, "#17171a") : ""}${credit}</div></article>`
  }
  root.innerHTML = PALETTES.map((family, f) => `<section class="palettes__family"><h3>${symbolCell(family.color, family.symbol)}${family.name}</h3><div class="palettes__grid">${family.palettes.map((palette, p) => card(family, f, palette, p)).join("")}</div></section>`).join("") + `<dialog class="palettes__dialog"></dialog>`
  const dialog = root.querySelector("dialog")
  const all = PALETTES.flatMap((family, f) => family.palettes.map((_, p) => [f, p]))
  let shown_at = 0
  const render = () => {
    const [f, p] = all[shown_at]
    const family = PALETTES[f], palette = family.palettes[p], work = REFERENCES[palette.name]
    const works = work ? [work, ...(work.also ? [work.also] : [])] : []
    dialog.innerHTML = `<nav class="palettes__nav"><button data-step="-1" aria-label="Previous palette">&lt;</button><button data-step="1" aria-label="Next palette">&gt;</button><button data-close aria-label="Close">×</button></nav><h3>${symbolCell(palette.colors[0], palette.symbol)}${palette.name}<small>${family.name} · ${shown_at + 1} / ${all.length}</small></h3>${works.map(workPicture).join("")}${ringsOf(palette, palette.colors, family.transparent, null, true)}${palette.dark ? ringsOf(palette, palette.dark, false, "#17171a", true) : ""}<div class="palettes__tables">${colorTable(palette.colors, family.transparent, palette.dark ? "Light theme" : "Colors")}${palette.dark ? colorTable(palette.dark, false, "Dark theme") : ""}</div>`
  }
  const step = by => {
    shown_at = (shown_at + by + all.length) % all.length
    render()
  }
  const open = (f, p) => {
    shown_at = all.findIndex(([a, b]) => a === f && b === p)
    render()
    dialog.showModal()
  }
  document.addEventListener("keydown", e => {
    if (!dialog.open) return
    if (e.key === "ArrowLeft") step(-1)
    if (e.key === "ArrowRight") step(1)
  })
  dialog.addEventListener("click", e => {
    const button = e.target.closest("button")
    if (!button) return
    if (button.dataset.step) step(Number(button.dataset.step))
    if ("close" in button.dataset) dialog.close()
  })
  dialog.addEventListener("click", e => { if (e.target === dialog) dialog.close() })
  const cardOf = e => e.target.closest(".palettes__card")
  root.addEventListener("click", e => { const c = cardOf(e); if (c) open(Number(c.dataset.family), Number(c.dataset.palette)) })
  root.addEventListener("keydown", e => {
    const c = cardOf(e)
    if (c && (e.key === "Enter" || e.key === " ")) { e.preventDefault(); open(Number(c.dataset.family), Number(c.dataset.palette)) }
  })
}

if (typeof document !== "undefined") {
  document.querySelectorAll(".lanes").forEach(mount)
  document.querySelectorAll(".compass-rules").forEach(mountRules)
  document.querySelectorAll(".palettes").forEach(mountPalettes)
  document.querySelectorAll(".widths").forEach(mountWidths)
}

export {RULES, compassColor, compassNext, moveAxes, reachOf, toLab, fit, FINE, HUES, SHADES, JND, fits, linear}
