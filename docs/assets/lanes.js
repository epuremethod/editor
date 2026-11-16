// A prototype of the pen's lanes, drawn in each element ".lanes" of the
// page: hold one finger still, then move into a lane; the lift chooses. A
// drag that does not hold first draws ink. Under a free color, selectors
// fork without end: hue, then strength, then lightness, then hue again.
// The Palette cell chooses the lanes, a palette of Compass, or Mix. Under
// Mix, a lane is a blob of paint, and a ring around it adds a tube or
// another blob to it. Under Board, a small board on the page holds paint:
// the pen lays colors on it and mixes them, and a tap takes a color back.
// The settings
// ring holds the form of the rings: smooth, or hexagons. Every selector moves
// a color in a box of hue, strength and tone. The tone is a lightness placed
// on each hue's strongest color, and the strength is a share of the strongest
// color that the screen shows at that hue and lightness. So every value of
// the box fits the screen, and a move of the hue keeps the kind of color.

import {PALETTES} from "./palettes.js"

const HOLD = 330        // ms still before the lanes open
const SLOP = 7          // px a finger may move and still hold
const DEAD = 16         // px around the center that chooses nothing
const ENTER = DEAD      // px from the center where a color lane is entered: its ring covers the whole lane
const GAP = 12          // px between strokes that make one ink group
const TAP = 14          // px around a stroke where a finger selects it
const BOX = 8           // px from the selection to its dashed box
const UPRIGHT = 2       // a finger scrolls when its first move is this many times more vertical than sideways
const SIGN = 22         // px around the delete sign that a touch hits
const SAMPLE = 1.5      // px between the points of a stroke the eraser cuts
const CRUMB = 2         // px under which a piece the eraser leaves goes away
const KEEP = 16         // px around the entry where the lift keeps the color
const SWATCH = {x: 190, y: 170} // px from the center to the color's preview
const GAUGE = {w: 132, h: 62, margin: 14, most: 200} // the width's preview, in a corner, at its smallest
const DOUBLE = 36       // px up that double the width, and down that halve it
const FADE = {dead: 12, step: 9, by: 0.05, least: 0.05} // on the width cell, each 9 px sideways after 12 px moves the opacity by 5%
const MAX_WIDTH = 192   // the widest line of the table of widths on the page

// The widths of the width cell: four equal steps in each octave from 0.0625,
// so a step grows with the width. The table of the page stops at MAX_WIDTH.
// The pen has no widest line: the steps go on.
const WIDTHS = Array.from({length: 12}, (_, octave) => 0.0625 * 2 ** octave)
  .flatMap(low => [low, low * 1.25, low * 1.5, low * 1.75])
  .filter(width => width <= MAX_WIDTH)
const widthAt = n => 0.0625 * 2 ** Math.floor(n / 4) * (1 + (((n % 4) + 4) % 4) / 4)
function stepWidth(width, steps) {
  const near = Math.round(4 * Math.log2(Math.max(width, 0.0625) / 0.0625))
  const nearest = [-2, -1, 0, 1, 2].map(k => near + k).reduce((best, n) => (Math.abs(widthAt(n) - width) < Math.abs(widthAt(best) - width) ? n : best))
  return widthAt(Math.max(0, nearest + steps))
}
// A width in few characters, for a small place: .0625, 1.25, 32, 800, 1.6k.
const shortWidth = width => (width >= 1000 ? `${+(width / 1000).toPrecision(2)}k` : `${+width.toPrecision(3)}`.replace(/^0\./, "."))

// Rings: each ring is a whole circle around an apex behind its entry, open
// from the start. The angle picks the value; leaving the ring keeps it, and
// the next ring opens there.
const APEX = 60         // px from a ring's apex to its inner edge
const DEPTH = 56        // px from a ring's inner edge to its outer edge
const RING_CELL = Math.PI / 6 // rad of one hexagon of a ring: 12 round a circle
const PEEK = 0.3        // rad on each side of the next ring's axis, shown ahead
const GREY_KEEP = 0.19  // rad on each side of a grey's own place, where its hue ring keeps it grey


// Compass: short strokes across glued hexagons, always the same for the same
// color. The first stroke chooses a color of the palette. Every further
// stroke moves one value of the box, half as far as the stroke before. No
// value depends on the color before the first stroke.
const CELL = 18         // px from a hexagon's center to a corner
const HOP = CELL * Math.sqrt(3) // px between the centers of two neighbors
const STROKE = HOP * 0.75 // px from a center where the stroke counts and the next group opens
const ALL_COLORS = PALETTES.find(palette => palette.name === "All colors").colors
const HUES = ALL_COLORS.map(c => c.h)
const SHADES = [[0, 1], [1, 1], [1, -1], [0, -1], [-1, -1], [-1, 1]] // [stronger, lighter] of each direction
const FINE = [{l: 0.18}, {c: 0.36}, {h: 60}, {l: -0.18}, {c: -0.36}, {h: -60}] // each direction is the opposite of the one three places on; l moves the tone, c the share

const TEXT = {light: 0.18, dark: 0.93} // the lightness of the text color in each theme
// The ends look black and white: their contrast with pure black and pure white is 1.03:1 and 1.06:1.
const DARK = 0.12       // the darkest lightness
const LIGHT = 0.98      // the lightest lightness
const GREY = 0.02       // the chroma under which a color has no visible hue
// The first stroke after a color moves half the tone, the whole strength, or
// half the angle between two hues of All colors. A move of l moves the tone.
const FIRST_STEP = {l: 0.5, c: 1, h: 360 / ALL_COLORS.length / 2}

// Mix: a ring around the blob holds twelve colors to add, each in its own
// direction. White is at the top and black at the bottom. The five blobs of
// the lanes take the weak side, and five tubes, the colors of All colors,
// take the strong side. The distance from the center is the amount: nothing
// in the center, the whole color at the outer edge. A move past the outer
// edge takes the color whole, and the next ring opens there.
const MIX = {inner: 16, outer: 80} // px from the center of a mix ring to its edges
const MIX_BANDS = 16    // steps of amount drawn across a mix ring
const MIX_CELL = Math.PI / 6 // rad of one color of a mix ring: 12 round the circle
const WHITE = {l: LIGHT, c: 0, h: 0}
const BLACK = {l: DARK, c: 0, h: 0}
const TUBES = [1, 2, 3, 4, 0].map(i => ALL_COLORS[i]) // magenta, blue, green, yellow, red: from the bottom to the top, as in All colors
// The amount grows as the square of the distance, so a small touch has room.
const touch = r => clamp((r - MIX.inner) / (MIX.outer - MIX.inner), 0, 1) ** 2
const mixSector = v => ((Math.round((Math.atan2(v.y, v.x) + Math.PI / 2) / MIX_CELL) % 12) + 12) % 12

// Board: a rectangle of paint on the page. A finger moves it, and any
// pointer moves it by its grip. The pen lays its color on an empty place.
// A stroke that starts on paint takes that paint. Along a stroke, the brush
// takes some of the paint under it and lays some of its own, so two colors
// fuse more with each pass. A tap on paint takes its color for the pen.
// Under the paint, five boxes each hold a brush: a width and an opacity. A
// tap on an empty box puts the pen's brush in it. A tap on a full box gives
// its brush to the pen. A hold on a box sets its width and its opacity, with
// no ring. The next box is the pressure, on or off: while it is on, the
// pressure of the pen sets the width of the ink and of the brush. The next
// box says what the brush has after each stroke of paint: the paint it holds
// with a full load, no paint, or the color of the last pick. A brush with no
// paint takes the color of the first paint it touches. The last box is the Paper switch:
// strokes or wet.
const BOARD = {
  cols: 80, rows: 50,   // cells of paint
  cell: 3,              // px of one cell
  grip: 18,             // px of the grip above the paint
  boxes: 8,             // boxes under the paint: the brushes, the pressure, the clean brush, then the Paper switch
  brushes: 5,           // boxes that hold a brush
  box: 32,              // px of the height of a box
  brush: 10,            // px from the pen to the edge of its brush
  step: 2,              // px between two touches of the brush along a stroke
  pickup: 0.1,          // share of the paint under it that the brush takes at each touch
  lay: 0.2,             // share of its paint that the brush lays on paint at each touch, in its center
}
// Wet paper: the paper holds paint in cells, under the ink. Each cell has a
// color and an amount, from 0 for bare paper to 1. The brush has a color and
// a load. A pick fills it. Each touch lays paint from the load, mixes the
// brush into the paint that is there, and takes some of that paint. The load
// runs out along the way: the brush then lays nothing on bare paper and only
// mixes. A full brush takes little, and an empty brush takes most.
// The tray of Wells (W): rows of square cells that float over the page, with
// the paint of the board above them when its B cell is on.
const TRAY = {
  cell: 36,             // px of one cell
  cols: 8,              // cells in a row
  grip: 18,             // px of the grip, on the side of the hand that writes
  rows: 2,              // rows of wells, above the row of tools
  tools: ["undo", "redo", "eraser", "paper", "pressure", "release", "surface", "picker"],
  pickers: ["R", "P", "T"], // what changes the color of a well: the rings, Compass, or the fixed Teacher colors
  line: {thin: 1, thick: 14, finest: 0.5, widest: 1600}, // px of the line that a well shows: thin up to a width of 0.5, thick from a width of 1600
  hold: 150,            // ms still on a well before its ring opens: a well has no stroke to wait for
  again: 170,           // ms between two steps of undo while its cell is held
}
// The ring of a well opens with the pen in the middle of its band, on the
// well's color, and the circle goes down, or up when the window has no room
// below. Its three options are discs inside the circle, near the pen, for a
// right hand from the left. More opens six hexagons, clockwise from the top;
// its own place stays empty.
const WELL = {
  options: ["clear", "line", "more"],
  from: 40,             // px from the center of the circle to an option
  apart: 0.9,           // rad between two options, seen from the center
  disc: 15,             // px of the radius of an option
  past: 82,             // px from the pen to the options under Compass, past its hexagons
}
const WELL_MORE = [{presses: true}, {release: "refill"}, null, {release: "keep"}, {release: "clean"}, {presses: false}]
const LARGE = 500000    // cells of paint over which the paper is not stored and keeps 3 steps of undo
const WET = {
  cell: 2,              // px of one cell: 2, or one pixel of the screen, by the choice of the bar
  lay: 0.5,             // share of its paint that a touch lays in its center, at full opacity
  pickup: 0.12,         // share of the paint under it that an empty brush takes at each touch
  dry: 1500,            // px of a stroke that empty a full brush
  undo: 30,             // steps of undo that keep the paint
  light: 1 / 16,        // share of the pen's width at the lightest pressure
  hard: 4,              // share of the pen's width at the hardest pressure
  // The curve from Anna's pressure trial of 2026-11-15: seven lines, one
  // for each width from 1/16 to 4 times, with the marks shown. The medians
  // of her pressures were 0.015, 0.041, 0.087, 0.129, 0.158, 0.219 and
  // 0.354. A power of 1.7 through 0.163 fits the six widest within 40%. A
  // dot presses twice as hard as a line, so her dots do not count here.
  press: {normal: 0.163, power: 1.7},
  calm: 120,            // ms that the pressure takes to follow the pen: a hand trembles faster than this
}
// The width of the brush for a pressure, as a share of the pen's width: 1 at
// the normal pressure, and a power of the pressure on both sides, between
// the lightest and the hardest share.
const pressWidth = press => clamp((press / WET.press.normal) ** WET.press.power, WET.light, WET.hard)
// The pressure of a pointer, from 0 to 1. Only a pen gives one: a mouse and
// a finger count as the normal pressure, where the brush has the pen's width.
const pressOf = e => (e.pointerType === "pen" && e.pressure > 0 ? e.pressure : WET.press.normal)
const RELEASES = ["keep", "clean", "refill"] // what the brush has after a stroke of paint
const gamma = v => Math.round(255 * (v <= 0.0031308 ? 12.92 * v : 1.055 * v ** (1 / 2.4) - 0.055))

const LABELS = {
  board: "Board", wells: "Wells", mix: "Mix", wet: "wet paper", strokes: "strokes", rings: "Ring", smooth: "smooth", hexagons: "hexagons", light: "light", dark: "dark",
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
const turned = (u, a) => ({x: u.x * Math.cos(a) - u.y * Math.sin(a), y: u.x * Math.sin(a) + u.y * Math.cos(a)})

// The five slots, in OKLCH.
const start = () => [
  {l: 0.18, c: 0, h: 0, name: "text"},
  {l: 0.534, c: 0.097, h: 224, name: "accent"},
  {l: 0.608, c: 0.204, h: 24, name: "red"},
  {l: 0.623, c: 0.182, h: 258, name: "blue"},
  {l: 0.775, c: 0.162, h: 72, name: "amber"},
]

// Two kinds of ring, clockwise from the top. A first ring has eight lanes:
// five colors glued around the center on the strong side, the Palette cell at
// the upper right, the width directly right and More just below it. Every
// other ring is a center hexagon with up to six glued neighbors. More is
// always at the lower right, and opens the next ring centered on the finger;
// a ring with no More leaves that place empty. These rings are for a right hand: the left is its strong side, the
// right its weak side. A left hand mirrors every ring. The hand switch stays
// at the top, the place that a mirror does not move, so it stays under the
// finger when it flips.
const LANES = 8
const color = slot => ({slot})
const isSwitch = item => item === "hand" || item === "form" || item === "theme" || item === "paper"
const RINGS = [
  [color(3), "palette", "width", "more", color(4), color(2), color(0), color(1)],
  ["undo", "redo", "more", "paint", "pen", "eraser"],
  ["hand", "paper", null, "theme", "form", null],
  [{hue: 0}, "palette", "width", "more", {hue: 1}, {hue: 2}, {hue: 3}, {hue: 4}],
]
const COMPASS_RING = 3  // the first ring under Compass: five colors of the palette, the Palette cell, the width and More
// The palette ring: All colors at the top, Mix at the upper right, Board at the lower right, Wells at the bottom, Teacher at the lower left and Ring at the upper left. Steps (N) has no cell.
const PALETTES_PAGE = RINGS.length
const paletteNamed = name => PALETTES.findIndex(palette => palette.name === name)
RINGS.push([{palette: paletteNamed("All colors")}, {mix: true}, {board: true}, {wells: true}, {palette: paletteNamed("Teacher")}, {lanes: true}])
const opensRing = item => item === "more" || item === "palette"
function nextPage(item, page) {
  if (item === "palette") return PALETTES_PAGE
  return page === COMPASS_RING ? 1 : page + 1
}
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

// The strength of a color is a share, from 0 for grey to 1 for the strongest
// chroma that sRGB holds at its hue and lightness.
const most = (l, h) => fit(l, 0.37, h)
function toShare(c) {
  const top = most(c.l, c.h)
  return {l: c.l, s: top > 1e-5 ? clamp(c.c / top, 0, 1) : 0, h: c.h}
}

// The lightness of the strongest color of each whole hue. The chroma that
// fits is highest there, and falls on both sides. That lightness bends
// sharply at the corners of sRGB, which shows as bands in a hue ring, so the
// table is smoothed over 12° of hue. At tone 0.5 and full strength, this
// keeps 98% of the strongest chroma on average, and 81% at worst, at 142°.
const SMOOTH = 12       // degrees of hue in the smoothing of CUSPS
const CUSPS = (() => {
  const raw = Array.from({length: 360}, (_, h) => {
    let lo = 0.05, hi = 0.999
    for (let i = 0; i < 40; i++) {
      const a = lo + (hi - lo) / 3, b = hi - (hi - lo) / 3
      if (most(a, h) < most(b, h)) lo = a
      else hi = b
    }
    return (lo + hi) / 2
  })
  return raw.map((_, h) => {
    let sum = 0, weight = 0
    for (let d = -3 * SMOOTH; d <= 3 * SMOOTH; d++) {
      const k = Math.exp(-(d * d) / (2 * SMOOTH * SMOOTH))
      sum += k * raw[(h + d + 360) % 360]
      weight += k
    }
    return sum / weight
  })
})()
function cuspOf(h) {
  const x = ((h % 360) + 360) % 360, i = Math.floor(x) % 360
  return mix(CUSPS[i], CUSPS[(i + 1) % 360], x - Math.floor(x))
}

// The tone is a lightness from 0, the darkest, to 1, the lightest. For a
// strong color it is placed on the strongest color of the hue: 0.5 is that
// lightness, in a straight line to each end, so a vivid color stays vivid in
// every hue. For a weak color it is the lightness itself, the same in every
// hue, because the eye sees mostly the lightness of a weak color. Between,
// the two blend by the strength, along a smooth step that keeps a strong
// color strong and a weak color at its lightness. Hue, share and tone make a
// box with no hole.
const kindOf = s => s * s * (3 - 2 * s)
function lightOf(t, h, s) {
  const top = cuspOf(h)
  const kind = t <= 0.5 ? DARK + (top - DARK) * t * 2 : top + (LIGHT - top) * (t - 0.5) * 2
  const plain = DARK + (LIGHT - DARK) * t
  const w = kindOf(clamp(s, 0, 1))
  return (1 - w) * plain + w * kind
}
// The lightness grows with the tone, so the tone of a lightness is found by halving.
function toneOf(l, h, s) {
  let lo = 0, hi = 1
  for (let i = 0; i < 40; i++) {
    const mid = (lo + hi) / 2
    if (lightOf(mid, h, s) < l) lo = mid
    else hi = mid
  }
  return (lo + hi) / 2
}
// A color from the box keeps its place in the box, hidden from a copy. So a
// grey, a black or a white keeps the hue and the share it had, and a gesture
// does not jump.
function fromBox(q) {
  const l = lightOf(q.t, q.h, q.s)
  const color = {l, c: clamp(q.s, 0, 1) * most(l, q.h), h: q.h}
  Object.defineProperty(color, "box", {value: q})
  return color
}
// The share comes from the color's own lightness, then the tone from the share.
function toBox(c) {
  if (c.box) return c.box
  const s = toShare(c).s
  return {h: c.h, s, t: toneOf(c.l, c.h, s)}
}
const strongest = h => fromBox({h, s: 1, t: 0.5})
// A move of strength keeps the hue and the lightness: the share moves, and
// the tone is found again for the same lightness. At black and white the
// tone stays at its end.
const withShare = (q, s) => ({...q, s, t: toneOf(lightOf(q.t, q.h, q.s), q.h, s)})
const css = c => {
  const s = shown(c)
  return `oklch(${s.l.toFixed(4)} ${s.c.toFixed(4)} ${s.h.toFixed(2)})`
}

// Flat-top hexagons, with one center at the origin.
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

// The value of a ring at an angle a from straight ahead, in rad. Each value
// moves in the box, so the other two keep their place: a strong color stays
// strong. The hue holds every hue once round the circle: one degree of
// direction is one degree of hue. Strength and lightness hold their whole
// range once: to the right of the path the value rises, up to its top
// behind, and to the left it falls, down to its bottom behind, so the seam
// is behind. A left hand mirrors the sides. In hexagons, the hue moves in
// steps of 30°, and each side of the other rings in five steps.
function ringPick(color, param, a, cells, left) {
  const q = {...toBox(color)}
  if (param === "h") {
    const turn = cells ? Math.round(a / RING_CELL) * RING_CELL : a
    q.h = (((q.h + (turn * 180) / Math.PI) % 360) + 360) % 360
    // A grey from outside the box has no hue to keep: away from its own place, the hue brings its strongest color.
    if (!color.box && color.c < GREY && Math.abs(turn) > GREY_KEEP) return strongest(q.h)
    return fromBox(q)
  }
  let u = clamp(a / Math.PI, -1, 1) * (left ? -1 : 1)
  if (cells) u = clamp(Math.round(u * 6), -5, 5) / 5
  const rise = (v, top) => (u >= 0 ? v + (top - v) * u : v * (1 + u))
  return fromBox(param === "c" ? withShare(q, rise(q.s, 1)) : {...q, t: rise(q.t, 1)})
}

// A painter's mix of a share w of color b into color a. The lightness moves
// in a straight line. The hue turns the short way, and each color pulls it
// by its chroma, so a grey does not move the hue. The chroma is the mean of
// two mixes: one along the turn of the hue, which keeps it, and one straight
// through Oklab, which loses it between far hues. So yellow and blue give a
// green, weaker than both, and two opposite colors give a dull color.
function blend(a, b, w) {
  const pull = w * b.c, total = (1 - w) * a.c + pull
  const turn = ((b.h - a.h + 540) % 360) - 180
  const h = total > 1e-6 ? (a.h + (turn * pull) / total + 360) % 360 : a.h
  const p = toLab(a), q = toLab(b)
  const straight = Math.hypot(mix(p.a, q.a, w), mix(p.b, q.b, w))
  const l = mix(a.l, b.l, w)
  return {l, c: fit(l, (mix(a.c, b.c, w) + straight) / 2, h), h}
}

function wave(now, lo, hi, f) {
  const span = hi - lo
  if (span <= 0) return lo
  const u = clamp(now, lo, hi) - lo + f * 2 * span
  const m = ((u % (2 * span)) + 2 * span) % (2 * span)
  return lo + (m <= span ? m : 2 * span - m)
}


// A color of All colors. A tone, for the comparison of rules: dx and dy are -1, 0 or 1.
function compassColor(i, dx = 0, dy = 0) {
  if (!dx && !dy) return ALL_COLORS[i]
  const {h, t} = toBox(ALL_COLORS[i])
  return fromBox({h, s: [0.35, 0.72, 1][dx + 1], t: clamp(t + dy * 0.2, 0, 1)})
}
const compassDir = i => ({x: Math.sin((i * Math.PI) / 3), y: -Math.cos((i * Math.PI) / 3)})
const compassSector = v => ((Math.round(Math.atan2(v.x, -v.y) / (Math.PI / 3)) % 6) + 6) % 6

const axisMove = (step, i) => [{l: step.l}, {c: step.c}, {h: step.h}, {l: -step.l}, {c: -step.c}, {h: -step.h}][i]

// The color that direction i of a group gives: each stroke moves half as far
// as the stroke before.
const compassNext = (group, i) => moveAxes(group.color, axisMove(FIRST_STEP, i), 2 ** (1 - group.level))

// Steps: the first ring of All colors, then one stroke moves one value of
// the box by one notch. The same way moves the same amount; each turn back
// on a value halves its notch from then on. A move that cannot happen, or
// that would not change the color, is an empty cell.
const NOTCH = {l: 0.25, c: 0.25, h: 18} // a quarter of the tone, a quarter of the strength, a quarter of the 72° between two colors of the first ring
const AXIS = ["l", "c", "h", "l", "c", "h"]
const WAY = [1, 1, 1, -1, -1, -1]
const startStep = color => ({color: fromBox({...toBox(color), s: 1, t: 0.5}), notch: NOTCH, way: {}})
function stepNext(step, i) {
  const a = AXIS[i], way = WAY[i], q = toBox(step.color)
  if (a === "h" && q.s < 1e-6) return null
  if (a === "c" && (q.t < 1e-6 || q.t > 1 - 1e-6)) return null
  const now = a === "l" ? q.t : q.s
  if (a !== "h" && (way > 0 ? now > 1 - 1e-6 : now < 1e-6)) return null
  const notch = step.way[a] && step.way[a] !== way ? step.notch[a] / 2 : step.notch[a]
  return {color: moveAxes(step.color, {[a]: way * notch}, 1), notch: {...step.notch, [a]: notch}, way: {...step.way, [a]: way}}
}

// The direction of the hexagon under p, or null in the center of the group.
function compassCell(node, p) {
  const v = sub(p, node)
  return Math.hypot(...snap(v.x, v.y, CELL)) < 1 ? null : compassSector(v)
}


function mount(root) {
  // The palette selector chooses the rings of the lanes or a palette of Compass.
  let design = ["compass", "mix", "board", "wells"].includes(prefs.design) ? prefs.design : "rings"
  const picks = () => design === "compass" || floats()
  const floats = () => design === "board" || design === "wells"
  let form = prefs.form || "smooth"
  let theme = prefs.theme === "dark" ? "dark" : "light"
  let paperKind = prefs.paper === "wet" ? "wet" : "strokes"
  // The cells of the paint: 2 px, or one pixel of the screen.
  let fine = !!prefs.fine
  const cellSize = () => (fine ? 1 / (devicePixelRatio || 1) : 2)
  WET.cell = cellSize()
  const large = () => paper.cols * paper.rows > LARGE
  const wets = () => paperKind === "wet" && tool === "ink"
  const themed = () => start().map((s, i) => (i === 0 ? {...s, l: TEXT[theme]} : s))
  const paperInk = () => (theme === "dark" ? "#fff" : "#000")
  root.innerHTML = `<div class="lanes__bar">
    <span class="lanes__settings"></span>
    <span>ink <span class="lanes__now"></span></span>
    <button class="lanes__wells">W</button>
    <button class="lanes__reset">reset</button>
    <button class="lanes__fine"></button>
    <button class="lanes__full"></button>
    <span class="lanes__hint"></span>
    <span class="lanes__feel"></span>
  </div><div class="lanes__stage"><canvas></canvas><canvas></canvas><canvas></canvas></div>`
  root.dataset.theme = theme
  // The ink takes the touches of the paper. The board has a canvas of its
  // own, fixed in the window, so it can leave the paper and a scroll does
  // not move it. The last canvas shows the rings and the selection: it
  // covers the window and takes no touch, so the rings show at every place
  // of the board.
  const [inkCanvas, boardCanvas, canvas] = root.querySelectorAll("canvas")
  boardCanvas.style.cssText = "position:fixed;inset:auto;display:none;z-index:2;border-radius:6px;box-shadow:0 2px 10px rgba(0,0,0,0.18)"
  canvas.style.cssText = "position:fixed;inset:0;width:100vw;height:100vh;pointer-events:none;z-index:3"
  const bx = boardCanvas.getContext("2d")
  const listen = (type, fn, options) => [inkCanvas, boardCanvas].forEach(c => c.addEventListener(type, fn, options))
  const ink = inkCanvas.getContext("2d")
  const ctx = canvas.getContext("2d")
  const layer = document.createElement("canvas")
  const lctx = layer.getContext("2d")
  let g = ctx
  const hint = root.querySelector(".lanes__hint")
  const feeling = root.querySelector(".lanes__feel")
  const now = root.querySelector(".lanes__now")
  const settings = root.querySelector(".lanes__settings")
  const cells = () => form === "hexagons"
  const ringValue = (ring, a, inCells = cells()) => ringPick(ring.base, ring.param, a, inCells, hand === "left")

  let slots, current, picked, pickedCell, width, alpha, brushes, brush, loaded, release, presses, strokes, tool, past, future, selection
  const tray = {wells: [], surface: false, picker: "R"}
  // The wells at the start: the five colors, three brushes and a highlighter.
  const freshWells = () => [
    ...slots.map(({l, c, h}) => ({color: {l, c, h}})), null, null, null,
    {brush: {width: 1.5, alpha: 1}}, {brush: {width: 3, alpha: 1}}, {brush: {width: 8, alpha: 1}},
    {color: {l: slots[4].l, c: slots[4].c, h: slots[4].h}, brush: {width: 16, alpha: 0.35}}, null, null, null, null,
  ]
  let paletteChoice = Number.isInteger(prefs.palette) && PALETTES[prefs.palette] ? prefs.palette : 0
  const colorsOf = p => {
    const palette = PALETTES[p]
    return theme === "dark" && palette.dark ? palette.dark : palette.colors
  }
  const reset = () => {
    slots = themed()
    current = 0
    picked = null
    pickedCell = null
    width = 3
    alpha = 1
    brushes = new Array(BOARD.brushes).fill(null)
    brush = null
    Object.assign(tray, {wells: freshWells(), surface: false, picker: "R"})
    loaded = null
    release = "refill"
    presses = true
    tool = "ink"
    past = []
    future = []
    selection = new Set()
    strokes = sample()
    board.cells.fill(null)
    board.pixels.data.fill(0)
    board.dirty = true
    if (paper.pixels) {
      paper.a.fill(0)
      paper.pixels.data.fill(0)
      paper.box = [0, 0, paper.cols - 1, paper.rows - 1]
    }
    paper.any = false
    draw()
  }

  // ── Wet paper ────────────────────────────────────────────────────────────

  const paper = {cols: 0, rows: 0, l: null, c: null, h: null, a: null, pixels: null, picture: document.createElement("canvas"), dirty: false, any: false}

  function paintPixel(i) {
    const x = i % paper.cols, y = (i - x) / paper.cols, box = paper.box
    if (!box) paper.box = [x, y, x, y]
    else {
      if (x < box[0]) box[0] = x
      if (y < box[1]) box[1] = y
      if (x > box[2]) box[2] = x
      if (y > box[3]) box[3] = y
    }
    const rgb = linear(paper.l[i], paper.c[i], paper.h[i]), data = paper.pixels.data
    for (let k = 0; k < 3; k++) data[4 * i + k] = gamma(clamp(rgb[k], 0, 1))
    data[4 * i + 3] = Math.round(paper.a[i] * 255)
  }

  // New cells of this size, with the paint of from where the two overlap.
  function allocPaper(cols, rows, from) {
    const next = {cols, rows, l: new Float32Array(cols * rows), c: new Float32Array(cols * rows), h: new Float32Array(cols * rows), a: new Float32Array(cols * rows)}
    if (from && from.a) {
      const wide = Math.min(cols, from.cols)
      for (let y = 0; y < Math.min(rows, from.rows); y++) {
        for (const k of ["l", "c", "h", "a"]) next[k].set(from[k].subarray(y * from.cols, y * from.cols + wide), y * cols)
      }
    }
    Object.assign(paper, next, {pixels: new ImageData(cols, rows), dirty: true})
    paper.picture.width = cols
    paper.picture.height = rows
    for (let i = 0; i < cols * rows; i++) if (paper.a[i] > 0) paintPixel(i)
    paper.box = [0, 0, cols - 1, rows - 1]
  }

  // The paint in cells of another size: each new cell takes the paint of
  // the old cell under its center. The steps of undo lose their paint,
  // because it is in the old cells.
  function rescalePaper(cell) {
    const old = paper.a ? copyPaint() : null, was = WET.cell
    WET.cell = cell
    for (const step of [...past, ...future]) delete step.paint
    const box = inkCanvas.getBoundingClientRect()
    allocPaper(Math.max(1, Math.ceil(box.width / cell)), Math.max(1, Math.ceil(box.height / cell)), null)
    if (!old || !paper.any) return
    for (let y = 0; y < paper.rows; y++) {
      const oy = Math.floor(((y + 0.5) * cell) / was)
      if (oy >= old.rows) break
      for (let x = 0; x < paper.cols; x++) {
        const ox = Math.floor(((x + 0.5) * cell) / was)
        if (ox >= old.cols) break
        const from = oy * old.cols + ox
        if (old.a[from] === 0) continue
        const i = y * paper.cols + x
        paper.l[i] = old.l[from]
        paper.c[i] = old.c[from]
        paper.h[i] = old.h[from]
        paper.a[i] = old.a[from]
        paintPixel(i)
      }
    }
  }

  // The paper grows with the stage and never shrinks, so no paint is lost.
  function sizePaper() {
    const box = inkCanvas.getBoundingClientRect()
    const cols = Math.ceil(box.width / WET.cell), rows = Math.ceil(box.height / WET.cell)
    if (cols > paper.cols || rows > paper.rows) allocPaper(Math.max(cols, paper.cols), Math.max(rows, paper.rows), paper)
  }

  const copyPaint = () => ({cols: paper.cols, rows: paper.rows, l: paper.l.slice(), c: paper.c.slice(), h: paper.h.slice(), a: paper.a.slice()})
  function setPaint(paint) {
    allocPaper(paint.cols, paint.rows, paint)
    sizePaper()
    paper.any = paper.a.some(v => v > 0)
  }
  // The paint before the first change of a gesture, for undo.
  const keepPaint = g => { if (!g.paintBefore) g.paintBefore = copyPaint() }

  // One touch of the brush on the paper.
  function wetDab(p, radius, strength) {
    const x = p.x / WET.cell, y = p.y / WET.cell, r = Math.max(radius / WET.cell, 0.8)
    const cx0 = Math.floor(x), cy0 = Math.floor(y)
    if (cx0 >= 0 && cy0 >= 0 && cx0 < paper.cols && cy0 < paper.rows) {
      const i = cy0 * paper.cols + cx0
      const under = {l: paper.l[i], c: paper.c[i], h: paper.h[i]}
      if (paper.a[i] > 0.02) loaded.color = loaded.color ? blend(loaded.color, under, WET.pickup * paper.a[i] * (1 - 0.8 * loaded.load)) : under
    }
    // A clean brush has no paint until it touches some.
    if (!loaded.color) return
    const paint = loaded.color
    // The distance is to the near side of a cell, so the cell under the pen
    // takes the whole touch: a thin brush lays as much paint as a wide one.
    for (let cy = Math.max(0, Math.floor(y - r) - 1); cy <= Math.min(paper.rows - 1, Math.ceil(y + r) + 1); cy++) {
      for (let cx = Math.max(0, Math.floor(x - r) - 1); cx <= Math.min(paper.cols - 1, Math.ceil(x + r) + 1); cx++) {
        const d = Math.max(0, Math.hypot(cx + 0.5 - x, cy + 0.5 - y) - 0.5) / r
        if (d > 1) continue
        const i = cy * paper.cols + cx, k = strength * (1 - d * d), had = paper.a[i]
        if (had < 0.004 && loaded.load < 0.004) continue
        const mixed = had < 0.004 ? paint : blend({l: paper.l[i], c: paper.c[i], h: paper.h[i]}, paint, k)
        paper.l[i] = mixed.l
        paper.c[i] = mixed.c
        paper.h[i] = mixed.h
        paper.a[i] = had + (1 - had) * k * loaded.load
        paintPixel(i)
      }
    }
    paper.dirty = true
    paper.any = true
  }

  // What the brush has after a stroke of paint, by the choice of the board.
  // Keep: the paint it holds now, with a full load. Clean: no paint. Refill:
  // the color of the last pick, with a full load.
  function released() {
    if (release === "clean") loaded = {color: null, load: 0}
    else if (release === "refill") loaded = null
    else if (loaded && loaded.color) loaded = {color: loaded.color, load: 1}
  }

  // A stroke of the brush from a to b. The pen's width is the width of the
  // brush at the normal pressure, and its opacity is how much a touch lays. The
  // pressure of the pen makes the brush thinner or wider, from the pressure
  // at a to the pressure at b.
  function wetStroke(g, a, b) {
    keepPaint(g)
    g.painted = true
    g.wet = true
    if (!loaded) loaded = {color: shown(inkColor()), load: 1}
    const radiusAt = press => Math.max((width / 2) * (presses ? pressWidth(press) : 1), 0.5)
    const from = radiusAt(g.pressed), to = radiusAt(g.press)
    const step = Math.max(0.5, Math.min(from, to) / 3)
    const n = Math.ceil(dist(a, b) / step)
    for (let k = n ? 1 : 0; k <= n; k++) {
      wetDab(n ? add(a, scale(sub(b, a), k / n)) : a, n ? mix(from, to, k / n) : to, WET.lay * alpha)
      loaded.load = Math.max(0, loaded.load - step / WET.dry)
    }
  }

  // One color laid over a cell, as ink over paper.
  function layOver(i, color, share) {
    if (share <= 0) return
    const had = paper.a[i], now = had + (1 - had) * share
    const mixed = had < 0.004 ? color : blend({l: paper.l[i], c: paper.c[i], h: paper.h[i]}, color, share / now)
    paper.l[i] = mixed.l
    paper.c[i] = mixed.c
    paper.h[i] = mixed.h
    paper.a[i] = now
    paintPixel(i)
  }

  // A stroke of ink becomes paint: each cell takes the stroke once, by how
  // far it is inside the line. A filled area takes the cells inside its outline,
  // without its cuts.
  function soak(s) {
    const color = shown(colorOf(s)), share = s.alpha ?? 1
    const half = q => (s.width / 2) * (q.w ?? 1)
    const reach = s.paint ? 0 : Math.max(...s.points.map(half))
    const box = boundsOf([s])
    const x0 = Math.max(0, Math.floor((box.left - reach) / WET.cell) - 1), x1 = Math.min(paper.cols - 1, Math.ceil((box.right + reach) / WET.cell) + 1)
    const y0 = Math.max(0, Math.floor((box.top - reach) / WET.cell) - 1), y1 = Math.min(paper.rows - 1, Math.ceil((box.bottom + reach) / WET.cell) + 1)
    if (x1 < x0 || y1 < y0) return
    const center = (cx, cy) => ({x: (cx + 0.5) * WET.cell, y: (cy + 0.5) * WET.cell})
    if (s.paint) {
      for (let cy = y0; cy <= y1; cy++) {
        for (let cx = x0; cx <= x1; cx++) {
          const q = center(cx, cy)
          if (inOutline(q, s.points) && !s.cuts.some(c => toSegment(q, c.a, c.b) < c.width / 2)) layOver(cy * paper.cols + cx, color, share)
        }
      }
      return
    }
    const wide = x1 - x0 + 1, inside = new Float32Array(wide * (y1 - y0 + 1)).fill(-Infinity)
    const points = s.points.length > 1 ? s.points : [s.points[0], s.points[0]]
    for (let k = 1; k < points.length; k++) {
      const a = points[k - 1], b = points[k], here = (half(a) + half(b)) / 2, pad = here + WET.cell
      const sx0 = Math.max(x0, Math.floor((Math.min(a.x, b.x) - pad) / WET.cell)), sx1 = Math.min(x1, Math.ceil((Math.max(a.x, b.x) + pad) / WET.cell))
      const sy0 = Math.max(y0, Math.floor((Math.min(a.y, b.y) - pad) / WET.cell)), sy1 = Math.min(y1, Math.ceil((Math.max(a.y, b.y) + pad) / WET.cell))
      for (let cy = sy0; cy <= sy1; cy++) {
        for (let cx = sx0; cx <= sx1; cx++) {
          const j = (cy - y0) * wide + cx - x0
          inside[j] = Math.max(inside[j], here - toSegment(center(cx, cy), a, b))
        }
      }
    }
    for (let cy = y0; cy <= y1; cy++) {
      for (let cx = x0; cx <= x1; cx++) {
        const d = inside[(cy - y0) * wide + cx - x0]
        if (d > -Infinity) layOver(cy * paper.cols + cx, color, share * clamp(d / WET.cell + 0.5, 0, 1))
      }
    }
  }

  // On wet paper, all the drawing is paint: the switch to wet turns every
  // stroke into paint, the filled areas first, as they are drawn. One step
  // of undo brings the strokes back.
  function flatten() {
    if (!strokes.length) return
    const before = strokes.slice()
    before.paint = copyPaint()
    past.push(before)
    future = []
    strokes.filter(s => s.paint).forEach(soak)
    strokes.filter(s => !s.paint).forEach(soak)
    strokes = []
    selection = new Set()
    paper.dirty = true
    paper.any = true
    if (gesture) gesture.before = strokes.slice()
  }

  function setPaper(kind) {
    paperKind = kind
    remember({paper: kind})
    if (kind === "wet") flatten()
  }

  // The eraser takes the paint off the cells in its band.
  function wipe(a, b) {
    const reach = Math.max(width / 2, WET.cell)
    const x0 = Math.max(0, Math.floor((Math.min(a.x, b.x) - reach) / WET.cell)), x1 = Math.min(paper.cols - 1, Math.ceil((Math.max(a.x, b.x) + reach) / WET.cell))
    const y0 = Math.max(0, Math.floor((Math.min(a.y, b.y) - reach) / WET.cell)), y1 = Math.min(paper.rows - 1, Math.ceil((Math.max(a.y, b.y) + reach) / WET.cell))
    for (let cy = y0; cy <= y1; cy++) {
      for (let cx = x0; cx <= x1; cx++) {
        const i = cy * paper.cols + cx
        if (paper.a[i] === 0 || toSegment({x: (cx + 0.5) * WET.cell, y: (cy + 0.5) * WET.cell}, a, b) > reach) continue
        keepPaint(gesture)
        gesture.painted = true
        paper.a[i] = 0
        paintPixel(i)
        paper.dirty = true
      }
    }
  }

  // The paint in a text: one byte for each of the lightness, the chroma, the hue and the amount of a cell.
  function packPaint() {
    // A large paper does not fit in the storage of the browser.
    if (!paper.any || large()) return null
    const n = paper.cols * paper.rows, bytes = new Uint8Array(4 * n)
    for (let i = 0; i < n; i++) {
      if (paper.a[i] === 0) continue
      bytes[4 * i] = Math.round(paper.l[i] * 255)
      bytes[4 * i + 1] = Math.round(clamp(paper.c[i] / 0.4, 0, 1) * 255)
      bytes[4 * i + 2] = Math.round((paper.h[i] / 360) * 255)
      bytes[4 * i + 3] = Math.round(paper.a[i] * 255)
    }
    let text = ""
    for (let i = 0; i < bytes.length; i += 0x8000) text += String.fromCharCode.apply(null, bytes.subarray(i, i + 0x8000))
    return {cols: paper.cols, rows: paper.rows, cell: WET.cell, data: btoa(text)}
  }
  function unpackPaint(packed) {
    const n = packed.cols * packed.rows, text = atob(packed.data)
    if (text.length !== 4 * n) return
    const paint = {cols: packed.cols, rows: packed.rows, l: new Float32Array(n), c: new Float32Array(n), h: new Float32Array(n), a: new Float32Array(n)}
    for (let i = 0; i < n; i++) {
      paint.l[i] = text.charCodeAt(4 * i) / 255
      paint.c[i] = (text.charCodeAt(4 * i + 1) / 255) * 0.4
      paint.h[i] = (text.charCodeAt(4 * i + 2) / 255) * 360
      paint.a[i] = text.charCodeAt(4 * i + 3) / 255
    }
    WET.cell = packed.cell ?? 2
    setPaint(paint)
    if (WET.cell !== cellSize()) rescalePaper(cellSize())
  }

  // ── The board ────────────────────────────────────────────────────────────

  const board = {x: null, y: 0, cells: new Array(BOARD.cols * BOARD.rows).fill(null), pixels: new ImageData(BOARD.cols, BOARD.rows), picture: document.createElement("canvas"), dirty: true}
  board.picture.width = BOARD.cols
  board.picture.height = BOARD.rows
  const paintHeight = BOARD.rows * BOARD.cell
  const boardSize = {w: BOARD.cols * BOARD.cell, h: paintHeight + BOARD.grip + BOARD.box}
  // Under Wells the paint is as wide as a row of cells, so its cells are larger.
  const paintCell = () => (design === "wells" ? (TRAY.cell * TRAY.cols) / BOARD.cols : BOARD.cell)
  const surfaceHeight = () => (tray.surface ? BOARD.rows * paintCell() : 0)
  const size = () => (design === "wells" ? {w: TRAY.cell * TRAY.cols + TRAY.grip, h: surfaceHeight() + (TRAY.rows + 1) * TRAY.cell} : boardSize)
  // The top left corner of the paint.
  const paintOrigin = () => (design === "wells" ? {x: board.x + (hand === "left" ? TRAY.grip : 0), y: board.y} : {x: board.x, y: board.y + BOARD.grip})

  // The board starts in the top corner of the paper on the side of the hand.
  // Its place is a place of the window: it goes anywhere in the window and
  // never out of it, and it stays there when the page scrolls.
  function placeBoard(x, y) {
    const box = inkCanvas.getBoundingClientRect(), {w, h} = size()
    if (x === null) x = hand === "left" ? 16 : box.width - w - 16
    board.fx = clamp(box.left + x, 0, Math.max(0, innerWidth - w))
    board.fy = clamp(box.top + y, 0, Math.max(0, innerHeight - h))
    board.x = board.fx - box.left
    board.y = board.fy - box.top
  }

  // What a pointer touches of the board: its grip, its paint, a box of a brush, or nothing.
  function boardAt(p) {
    if (!floats() || board.hidden || board.x === null) return null
    const x = p.x - board.x, y = p.y - board.y
    if (design === "wells") {
      const {w, h} = size(), left = x - (hand === "left" ? TRAY.grip : 0)
      if (x < 0 || y < 0 || x > w || y > h) return null
      if (left < 0 || left >= TRAY.cell * TRAY.cols) return "grip"
      if (y < surfaceHeight()) return "paint"
      return {cell: cellKind(Math.min(TRAY.rows, Math.floor((y - surfaceHeight()) / TRAY.cell)), Math.floor(left / TRAY.cell))}
    }
    if (x < 0 || y < 0 || x > boardSize.w || y > boardSize.h) return null
    if (y < BOARD.grip) return "grip"
    if (y < BOARD.grip + paintHeight) return "paint"
    const i = Math.min(BOARD.boxes - 1, Math.floor((x / boardSize.w) * BOARD.boxes))
    return i < BOARD.brushes ? {box: i} : [{pressure: true}, {clean: true}, {toggle: true}][i - BOARD.brushes]
  }

  // ── The tray of Wells ────────────────────────────────────────────────────

  // A well holds a color, a brush, or the two. It can also hold options: the
  // pressure, and what the brush has after a stroke. A tool does its action.
  const cellKind = (row, i) => (row < TRAY.rows ? {well: row * TRAY.cols + i} : {tool: TRAY.tools[i]})
  const TEACHER = paletteNamed("Teacher")
  // Under T, the first row shows the fixed Teacher colors in place of its wells.
  const fixed = cell => tray.picker === "T" && cell.well < TRAY.cols
  const penColor = () => copy(shown(inkColor()))
  const sameColor = (a, b) => !!a && !!b && Math.abs(a.l - b.l) < 1e-3 && Math.abs(a.c - b.c) < 1e-3 && (Math.abs(a.h - b.h) < 0.05 || a.c < 1e-3)
  const wellColor = i => (tray.wells[i] && tray.wells[i].color) || penColor()
  const moreOption = cell => WELL_MORE[hand === "left" ? (6 - cell) % 6 : cell]

  // A well with nothing left in it is empty.
  function setWell(i, values) {
    const well = {...tray.wells[i], ...values}
    for (const key of Object.keys(well)) if (well[key] === undefined) delete well[key]
    tray.wells[i] = Object.keys(well).length ? well : null
  }

  // The pen takes what the well holds, and keeps the rest.
  function take(well) {
    if (well.color) pick(copy(well.color), null)
    if (well.brush) {
      ;({width, alpha} = well.brush)
      brush = null
    }
    if (well.presses !== undefined) presses = well.presses
    if (well.release) {
      release = well.release
      released()
    }
  }

  // A tap selects: the pen takes what the well holds. An empty well takes
  // the pen's color.
  function trayTap(g) {
    const cell = g.board.cell
    if (cell.well !== undefined) {
      const well = tray.wells[cell.well]
      if (fixed(cell)) { if (cell.well < 5) pickCell(TEACHER, cell.well) }
      else if (well) take(well)
      else setWell(cell.well, {color: penColor()})
    } else if (cell.tool === "undo" || cell.tool === "redo") {
      act(cell.tool)
      g.quiet = true
    } else if (cell.tool === "eraser") tool = tool === "eraser" ? "ink" : "eraser"
    else if (cell.tool === "paper") setPaper(paperKind === "wet" ? "strokes" : "wet")
    else if (cell.tool === "pressure") presses = !presses
    else if (cell.tool === "release") {
      release = RELEASES[(RELEASES.indexOf(release) + 1) % RELEASES.length]
      released()
    } else if (cell.tool === "surface") tray.surface = !tray.surface
    else if (cell.tool === "picker") {
      tray.picker = TRAY.pickers[(TRAY.pickers.indexOf(tray.picker) + 1) % TRAY.pickers.length]
      if (tray.picker !== "T" && pickedCell) pick(copy(picked), null)
    }
  }

  // Whether a hold does something on this cell.
  const holds = cell => (cell.well !== undefined ? !fixed(cell) : cell.tool === "undo" || cell.tool === "redo")

  // A hold on a well opens its ring under the pen. A hold on undo repeats it.
  function trayHold(g) {
    const cell = g.board.cell
    if (!holds(cell)) return
    if (cell.tool) {
      const again = () => { act(cell.tool); draw() }
      again()
      g.repeat = setInterval(again, TRAY.again)
      g.phase = "idle"
      g.quiet = true
      return
    }
    // The circle goes down from the pen, or up when the window has no room below.
    const way = inkCanvas.getBoundingClientRect().top + g.start.y + 2 * APEX + 1.5 * DEPTH + 20 < innerHeight ? 1 : -1
    const compass = tray.picker === "P", color = shown(wellColor(cell.well))
    const center = add(g.start, {x: 0, y: way * (APEX + DEPTH / 2)})
    const options = WELL.options.map((name, k) => {
      const a = (k - 1) * WELL.apart * (hand === "left" ? -1 : 1)
      const at = compass ? {x: g.start.x + Math.sin(a) * 2 * WELL.from, y: g.start.y + way * WELL.past} : {x: center.x + Math.sin(a) * WELL.from, y: center.y - way * Math.cos(a) * WELL.from}
      return {name, at}
    })
    g.phase = "menu"
    g.menu = {
      center: g.start, lane: null, trail: [g.start], swatch: corner(g.start), page: 0, value: null, well: cell.well, more: false, options,
      entered: {at: g.start, well: cell.well, base: null, compass},
      stack: [compass ? {node: g.start, level: 1, pick: null, color} : {apex: center, dir: {x: 0, y: -way}, param: "h", base: color}],
    }
    draw()
  }

  // A move in the ring of a well. An option under the pen takes the move:
  // Clear waits for the lift, Line enters the width, and More opens its
  // hexagons ahead of the pen. True when the move is not for the color.
  function wellMove(menu, p) {
    if (menu.more) {
      const v = sub(p, menu.center), cell = compassCell(menu.center, p)
      menu.lane = cell !== null && Math.hypot(...snap(v.x, v.y, CELL)) < HOP + 1 && moreOption(cell) ? cell : null
      return true
    }
    const e = menu.entered
    if (e.width) return false
    const option = e.compass || menu.stack.length === 1 ? menu.options.find(one => dist(p, one.at) < WELL.disc + 2) : null
    menu.lane = option ? option.name : null
    if (!option) return false
    menu.value = null
    if (option.name === "more") Object.assign(menu, {center: add(p, scale(unit(sub(p, e.at)), AHEAD)), more: true, lane: null, entered: null, stack: null})
    else if (option.name === "line") {
      const one = (tray.wells[menu.well] && tray.wells[menu.well].brush) || {width, alpha}
      Object.assign(menu, {entered: {at: p, base: one.width, alpha: one.alpha, width: true, well: menu.well}, value: one.width, alpha: one.alpha, stack: null})
    }
    return true
  }

  // A tap on a box: an empty box takes the pen's brush, a full box gives its
  // brush to the pen.
  function boxTap(i) {
    if (brushes[i]) ({width, alpha} = brushes[i])
    else brushes[i] = {width, alpha}
    brush = i
  }

  const cellOf = p => {
    const o = paintOrigin(), cx = Math.floor((p.x - o.x) / paintCell()), cy = Math.floor((p.y - o.y) / paintCell())
    return cx < 0 || cy < 0 || cx >= BOARD.cols || cy >= BOARD.rows ? -1 : cy * BOARD.cols + cx
  }
  const paintAt = p => board.cells[cellOf(p)] || null

  function setCell(i, color) {
    board.cells[i] = color
    const rgb = linear(color.l, color.c, color.h)
    for (let k = 0; k < 3; k++) board.pixels.data[4 * i + k] = gamma(clamp(rgb[k], 0, 1))
    board.pixels.data[4 * i + 3] = 255
    board.dirty = true
  }

  // One touch of the brush: it takes some of the paint under its center,
  // then lays its paint, whole on an empty cell and in part on paint, less
  // toward its edge.
  function dab(brush, p) {
    const under = paintAt(p)
    if (under) brush.color = blend(brush.color, under, BOARD.pickup)
    const o = paintOrigin(), x = (p.x - o.x) / paintCell(), y = (p.y - o.y) / paintCell(), r = BOARD.brush / paintCell()
    for (let cy = Math.max(0, Math.floor(y - r)); cy <= Math.min(BOARD.rows - 1, Math.ceil(y + r)); cy++) {
      for (let cx = Math.max(0, Math.floor(x - r)); cx <= Math.min(BOARD.cols - 1, Math.ceil(x + r)); cx++) {
        const d = Math.hypot(cx + 0.5 - x, cy + 0.5 - y)
        if (d > r) continue
        const i = cy * BOARD.cols + cx, old = board.cells[i]
        setCell(i, old ? blend(old, brush.color, BOARD.lay * (1 - d / r)) : brush.color)
      }
    }
  }

  // The eraser takes the paint off the cells of the board in its band.
  function rub(a, b) {
    const reach = Math.max(width / 2, paintCell())
    const {x: left, y: top} = paintOrigin(), cell = paintCell()
    const x0 = Math.max(0, Math.floor((Math.min(a.x, b.x) - reach - left) / cell)), x1 = Math.min(BOARD.cols - 1, Math.ceil((Math.max(a.x, b.x) + reach - left) / cell))
    const y0 = Math.max(0, Math.floor((Math.min(a.y, b.y) - reach - top) / cell)), y1 = Math.min(BOARD.rows - 1, Math.ceil((Math.max(a.y, b.y) + reach - top) / cell))
    for (let cy = y0; cy <= y1; cy++) {
      for (let cx = x0; cx <= x1; cx++) {
        const i = cy * BOARD.cols + cx
        if (!board.cells[i] || toSegment({x: left + (cx + 0.5) * cell, y: top + (cy + 0.5) * cell}, a, b) > reach) continue
        board.cells[i] = null
        board.pixels.data[4 * i + 3] = 0
        board.dirty = true
      }
    }
  }

  function smear(brush, a, b) {
    const n = Math.ceil(dist(a, b) / BOARD.step)
    for (let k = n ? 1 : 0; k <= n; k++) dab(brush, n ? add(a, scale(sub(b, a), k / n)) : a)
  }

  // A tap on paint takes its color for the pen. A tap of the pen on an
  // empty place lays one touch of its color. A tap of the eraser takes the
  // paint off.
  function boardTap(g) {
    if (g.board.cell) return trayTap(g)
    if (g.board.box !== undefined) return boxTap(g.board.box)
    if (g.board.pressure) { presses = !presses; return }
    if (g.board.clean) {
      release = RELEASES[(RELEASES.indexOf(release) + 1) % RELEASES.length]
      released()
      return
    }
    if (g.board.toggle) return setPaper(paperKind === "wet" ? "strokes" : "wet")
    if (tool === "eraser" && !g.finger && g.board === "paint") return rub(g.start, g.start)
    const color = paintAt(g.start)
    if (color) pick(copy(color), null)
    else if (!g.finger && g.board === "paint") dab({color: shown(inkColor())}, g.start)
  }

  // The try stays across a reload: the lanes, the pen, the ink, and the
  // board with its paint. The reset button clears it. Undo starts empty.
  const TRY = "lanes.try"
  const round = (v, k) => Math.round(v * k) / k
  function save() {
    const flat = c => c && [round(c.l, 1e4), round(c.c, 1e4), round(c.h, 100)]
    const data = {
      slots, current, picked, pickedCell, width, alpha, brushes, brush, release, presses, tool: tool === "eraser" ? "ink" : tool,
      strokes: strokes.map(s => ({...s, points: s.points.map(q => (q.w === undefined ? {x: round(q.x, 10), y: round(q.y, 10)} : {x: round(q.x, 10), y: round(q.y, 10), w: round(q.w, 1000)}))})),
      board: {x: board.fx, y: board.fy, hidden: !!board.hidden, cells: board.cells.map(flat)},
      tray,
      paint: packPaint(),
    }
    try { localStorage.setItem(TRY, JSON.stringify(data)) } catch {}
  }
  function restore() {
    let data
    try { data = JSON.parse(localStorage.getItem(TRY)) } catch {}
    if (!data || !Array.isArray(data.slots) || !Array.isArray(data.strokes)) return
    slots = data.slots
    current = data.current
    picked = data.picked
    pickedCell = data.pickedCell
    width = data.width
    alpha = data.alpha ?? 1
    release = RELEASES.includes(data.release) ? data.release : data.cleans ? "clean" : "refill"
    presses = data.presses ?? true
    released()
    if (Array.isArray(data.brushes) && data.brushes.length >= BOARD.brushes) {
      brushes = data.brushes.slice(0, BOARD.brushes)
      brush = data.brush < BOARD.brushes ? data.brush : null
    }
    tool = data.tool
    strokes = data.strokes
    if (data.board && data.board.cells.length === board.cells.length) {
      board.x = board.fx = data.board.x
      board.y = board.fy = data.board.y
      board.hidden = !!data.board.hidden
      data.board.cells.forEach((c, i) => c && setCell(i, {l: c[0], c: c[1], h: c[2]}))
    }
    if (data.paint) try { unpackPaint(data.paint) } catch {}
    const kept = data.tray
    if (kept && Array.isArray(kept.wells)) {
      // A tray kept before the wells were alike: a row of colors, the brushes, and the brushes with a color.
      const old = kept.wells.length === TRAY.cols && Array.isArray(kept.loads)
      const wells = old
        ? [...kept.wells.map(c => c && {color: c}), ...brushes.map(b => b && {brush: b}), ...kept.loads.map(one => one && {color: one.color, brush: {width: one.width, alpha: one.alpha}})]
        : kept.wells
      if (wells.length === TRAY.rows * TRAY.cols) Object.assign(tray, {wells, surface: !!kept.surface, picker: TRAY.pickers.includes(kept.picker) ? kept.picker : "R"})
    }
  }

  // The floating canvas at its place and size, clear, with the paint ready.
  function float() {
    const paper = inkCanvas.getBoundingClientRect()
    // The first place waits until the top of the paper is in the window, so the window does not push it away.
    const waits = board.x === null && (paper.top + 16 < 0 || paper.top + 16 + size().h > innerHeight)
    if (waits) {
      boardCanvas.style.display = "none"
      return false
    }
    if (board.x === null) placeBoard(null, 16)
    else placeBoard(board.fx - paper.left, board.fy - paper.top)
    if (board.dirty) {
      board.picture.getContext("2d").putImageData(board.pixels, 0, 0)
      board.dirty = false
    }
    const ratio = devicePixelRatio || 1, {w, h} = size()
    // The board goes away with the paper, when a scroll takes the paper out of the window.
    Object.assign(boardCanvas.style, {display: paper.bottom < 0 || paper.top > innerHeight ? "none" : "block", left: `${board.fx}px`, top: `${board.fy}px`, width: `${w}px`, height: `${h}px`})
    if (boardCanvas.width !== Math.round(w * ratio) || boardCanvas.height !== Math.round(h * ratio)) {
      boardCanvas.width = Math.round(w * ratio)
      boardCanvas.height = Math.round(h * ratio)
    }
    bx.setTransform(ratio, 0, 0, ratio, -board.x * ratio, -board.y * ratio)
    bx.clearRect(board.x, board.y, w, h)
    return true
  }

  // The tray is under the eyes all the time: flat, with thin lines and grey
  // symbols. Only the paint has color. A symbol is dark while its switch is on.
  function drawTray() {
    if (!float()) return
    const dark = theme === "dark", {w, h} = size(), C = TRAY.cell
    const look = dark
      ? {body: "#232327", line: "#35353b", soft: "#8b8b93", strong: "#f2f2f2", paint: "#1b1b1e"}
      : {body: "#fbfaf7", line: "#e4e1da", soft: "#8a877f", strong: "#17171a", paint: "#ffffff"}
    boardCanvas.style.boxShadow = `0 0 0 1px ${look.line}, 0 1px 5px rgba(0,0,0,${dark ? 0.4 : 0.1})`
    const o = paintOrigin(), top = board.y + surfaceHeight(), wide = C * TRAY.cols
    bx.save()
    bx.beginPath()
    bx.roundRect(board.x, board.y, w, h, 6)
    bx.clip()
    bx.fillStyle = look.body
    bx.fillRect(board.x, board.y, w, h)
    if (tray.surface) {
      bx.fillStyle = look.paint
      bx.fillRect(o.x, o.y, wide, surfaceHeight())
      bx.imageSmoothingEnabled = true
      bx.drawImage(board.picture, o.x, o.y, wide, surfaceHeight())
    }
    // The grip: three dots on the side of the hand that writes.
    const gripX = hand === "left" ? board.x : o.x + wide
    bx.fillStyle = look.soft
    for (let k = -1; k <= 1; k++) bx.fillRect(gripX + TRAY.grip / 2 - 1, board.y + h / 2 + k * 6 - 1, 2, 2)
    bx.strokeStyle = look.line
    bx.lineWidth = 1
    const rule = (x0, y0, x1, y1) => { bx.beginPath(); bx.moveTo(x0, y0); bx.lineTo(x1, y1); bx.stroke() }
    rule(hand === "left" ? o.x - 0.5 : o.x + wide + 0.5, board.y, hand === "left" ? o.x - 0.5 : o.x + wide + 0.5, board.y + h)
    for (let row = tray.surface ? 0 : 1; row <= TRAY.rows; row++) rule(o.x, top + row * C + 0.5, o.x + wide, top + row * C + 0.5)
    const pen = shown(inkColor()), erases = tool === "eraser"
    const outline = (x, y) => {
      bx.strokeStyle = look.strong
      bx.lineWidth = 1.5
      bx.beginPath()
      bx.roundRect(x + 3, y + 3, C - 6, C - 6, 5)
      bx.stroke()
    }
    // The line of a well is a sign of its width, not the width: its
    // thickness grows with the logarithm of the width, so the thinnest line
    // shows and the widest still looks like a line. A brush with a color is
    // horizontal. A brush with no color is a grey diagonal.
    const sampleLine = (x, y, one, color) => {
      const {thin, thick, finest, widest} = TRAY.line
      const t = clamp(mix(thin, thick, Math.log(one.width / finest) / Math.log(widest / finest)), thin, thick)
      const inset = 7 + t / 2, slant = color ? 0 : C / 2 - inset
      bx.save()
      bx.globalAlpha = one.alpha
      bx.strokeStyle = color || look.soft
      bx.lineWidth = t
      bx.lineCap = "round"
      bx.beginPath()
      bx.moveTo(x + inset, y + C / 2 + slant)
      bx.lineTo(x + C - inset, y + C / 2 - slant)
      bx.stroke()
      bx.restore()
    }
    const empty = (x, y) => {
      bx.fillStyle = look.line
      bx.fillRect(x + C / 2 - 1, y + C / 2 - 1, 2, 2)
    }
    const square = (x, y, fill) => {
      bx.fillStyle = fill
      bx.beginPath()
      bx.roundRect(x + 6, y + 6, C - 12, C - 12, 3)
      bx.fill()
    }
    // An option of a well shows in a corner of it: the pressure at the left, the brush after a stroke at the right.
    const tag = (x, y, name) => {
      bx.fillStyle = look.body
      bx.beginPath()
      bx.roundRect(x, y, 12, 12, 3)
      bx.fill()
      g = bx
      bx.save()
      bx.translate(x + 6, y + 6)
      bx.scale(0.55, 0.55)
      icon(name, 0, 0, look.strong)
      bx.restore()
      g = ctx
    }
    // The width of the brush of a well, in small numbers at its bottom right,
    // with no background: the well already shows much.
    const number = (x, y, width) => {
      bx.font = "8px ui-monospace, monospace"
      bx.textAlign = "right"
      bx.textBaseline = "alphabetic"
      bx.fillStyle = look.strong
      bx.fillText(shortWidth(width), x + C - 5, y + C - 5)
    }
    const taken = well => (!!well.color || !!well.brush) && (!well.color || (sameColor(well.color, pen) && !erases)) && (!well.brush || (well.brush.width === width && well.brush.alpha === alpha))
    tray.wells.forEach((well, k) => {
      const x = o.x + (k % TRAY.cols) * C, y = top + Math.floor(k / TRAY.cols) * C
      if (fixed({well: k})) {
        if (k >= 5) return
        square(x, y, css(colorsOf(TEACHER)[k]))
        if (!erases && pickedCell && pickedCell.palette === TEACHER && pickedCell.choice === k) outline(x, y)
        return
      }
      if (!well) return empty(x, y)
      if (well.brush) sampleLine(x, y, well.brush, well.color ? css(well.color) : null)
      else if (well.color) square(x, y, css(well.color))
      else empty(x, y)
      if (well.brush) number(x, y, well.brush.width)
      if (well.presses !== undefined) tag(x + 1, y + 1, well.presses ? "pressure" : "flat")
      if (well.release) tag(x + C - 13, y + 1, well.release)
      if (taken(well)) outline(x, y)
    })
    for (let i = 0; i < TRAY.cols; i++) {
      const x = o.x + i * C
      const name = TRAY.tools[i], cx = x + C / 2, cy = top + TRAY.rows * C + C / 2
      const on = name === "eraser" ? erases : name === "pressure" ? presses : name === "surface" ? tray.surface : name === "paper" ? paperKind === "wet" : false
      const idle = (name === "undo" && !past.length) || (name === "redo" && !future.length)
      g = bx
      bx.save()
      if (idle) bx.globalAlpha = 0.35
      icon(name === "paper" ? paperKind : name === "release" ? release : name === "surface" ? "B" : name === "picker" ? tray.picker : name, cx, cy, on ? look.strong : look.soft)
      bx.restore()
      g = ctx
      if (on) {
        bx.fillStyle = look.strong
        bx.fillRect(cx - 6, top + (TRAY.rows + 1) * C - 5, 12, 1.5)
      }
    }
    bx.restore()
  }

  function drawBoard() {
    if (!float()) return
    const dark = theme === "dark"
    boardCanvas.style.boxShadow = "0 2px 10px rgba(0,0,0,0.18)"
    bx.save()
    bx.fillStyle = dark ? "#26262b" : "#fff"
    bx.beginPath()
    bx.roundRect(board.x, board.y, boardSize.w, boardSize.h, 6)
    bx.fill()
    bx.restore()
    bx.save()
    bx.beginPath()
    bx.roundRect(board.x, board.y, boardSize.w, boardSize.h, 6)
    bx.clip()
    bx.fillStyle = dark ? "#3a3a41" : "#ece9e2"
    bx.fillRect(board.x, board.y, boardSize.w, BOARD.grip)
    bx.fillStyle = dark ? "#8a8a92" : "#a8a49a"
    for (let k = -1; k <= 1; k++) bx.fillRect(board.x + boardSize.w / 2 + k * 7 - 1.5, board.y + BOARD.grip / 2 - 1.5, 3, 3)
    bx.imageSmoothingEnabled = true
    bx.drawImage(board.picture, board.x, board.y + BOARD.grip, boardSize.w, paintHeight)
    const top = board.y + BOARD.grip + paintHeight, wide = boardSize.w / BOARD.boxes
    bx.fillStyle = dark ? "#303036" : "#f6f4ef"
    bx.fillRect(board.x, top, boardSize.w, BOARD.box)
    brushes.forEach((one, i) => {
      const left = board.x + i * wide
      bx.save()
      bx.beginPath()
      bx.rect(left + 2, top + 2, wide - 4, BOARD.box - 4)
      bx.clip()
      bx.fillStyle = dark ? "#26262b" : "#fff"
      bx.fill()
      if (one) {
        bx.globalAlpha = one.alpha
        bx.strokeStyle = css(inkColor())
        bx.lineWidth = one.width
        bx.lineCap = "round"
        bx.beginPath()
        bx.moveTo(left + 9 + Math.min(one.width, 14) / 2, top + BOARD.box / 2)
        bx.lineTo(left + wide - 9 - Math.min(one.width, 14) / 2, top + BOARD.box / 2)
        bx.stroke()
      }
      bx.restore()
      bx.lineWidth = i === brush ? 2 : 1
      bx.strokeStyle = i === brush ? paperInk() : dark ? "#55555c" : "#d9d9d9"
      bx.strokeRect(left + 2, top + 2, wide - 4, BOARD.box - 4)
    })
    const switchBox = (place, on, name) => {
      const left = board.x + (BOARD.brushes + place) * wide
      bx.fillStyle = on ? (dark ? "#55555c" : "#d9e6ec") : dark ? "#26262b" : "#fff"
      bx.fillRect(left + 2, top + 2, wide - 4, BOARD.box - 4)
      bx.lineWidth = on ? 2 : 1
      bx.strokeStyle = on ? paperInk() : dark ? "#55555c" : "#d9d9d9"
      bx.strokeRect(left + 2, top + 2, wide - 4, BOARD.box - 4)
      icon(name, left + wide / 2, top + BOARD.box / 2, paperInk())
    }
    g = bx
    switchBox(0, presses, "pressure")
    switchBox(1, false, release)
    switchBox(2, paperKind === "wet", paperKind)
    g = ctx
    bx.restore()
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
      line(220, 180, 90, 1, 3, 4),
    ]
  }

  const colorOf = s => {
    if (s.cell) return colorsOf(s.cell.palette)[s.cell.choice]
    return s.color
  }
  const inkColor = () => {
    if (!picks() || !picked) return slots[current]
    return pickedCell ? colorsOf(pickedCell.palette)[pickedCell.choice] : picked
  }

  function resize() {
    const ratio = devicePixelRatio || 1
    const box = inkCanvas.getBoundingClientRect()
    if (box.width === 0) return
    for (const c of [inkCanvas, layer]) {
      c.width = box.width * ratio
      c.height = box.height * ratio
    }
    canvas.width = innerWidth * ratio
    canvas.height = innerHeight * ratio
    for (const c of [ink, lctx]) c.setTransform(ratio, 0, 0, ratio, 0, 0)
    sizePaper()
    draw()
  }

  // ── Pointer ──────────────────────────────────────────────────────────────

  // What the last contact reported, as the browser gives it: the bar shows it.
  let felt = null // {type, now, most}
  const feel = (e, fresh) => { felt = {type: e.pointerType, now: e.pressure, most: fresh || !felt ? e.pressure : Math.max(felt.most, e.pressure)} }

  let gesture = null // {id, start, at, timer, phase: "press" | "draw" | "menu", stroke, menu}

  listen("pointerdown", e => {
    const finger = e.pointerType === "touch"
    if (gesture) {
      // The palm lands first: the pen takes over from a touch that did nothing yet.
      if (finger || !gesture.finger || gesture.phase !== "press") return
      clearTimeout(gesture.timer)
      gesture = null
    }
    feel(e, true)
    const p = point(e)
    if (presses && e.pointerType === "pen") p.w = pressWidth(pressOf(e))
    const sign = signOf()
    if (sign && dist(p, sign) < SIGN) return deletes()
    try { e.currentTarget.setPointerCapture(e.pointerId) } catch {}
    gesture = {id: e.pointerId, finger, start: p, at: p, phase: "press", points: [p], before: strokes.slice(), board: boardAt(p), since: performance.now(), press: pressOf(e), pressed: pressOf(e), time: e.timeStamp, placeholder: e.pointerType === "pen" ? e.pressure : null}
    document.documentElement.classList.add("lanes-active")
    // Under Wells a hold on the page opens nothing, so the pen has nothing to
    // wait for: its dot shows at the press, and the line goes on from it.
    if (design === "wells" && !finger && !gesture.board) {
      const g = gesture
      g.phase = "draw"
      g.last = p
      if (tool === "eraser") erase(p, p)
      else if (wets()) {
        g.wet = true
        wetStroke(g, p, p)
      } else {
        g.stroke = newStroke([p, {...p, x: p.x + 0.01}])
        strokes.push(g.stroke)
      }
      draw()
      return
    }
    // The pen on a well has no stroke to wait for, so its hold is short. A finger may still drag the tray.
    const well = !finger && gesture.board && gesture.board.cell && gesture.board.cell.well !== undefined
    gesture.timer = setTimeout(() => {
      // Under Wells, only a hold on a cell of the tray does something.
      if (gesture && design === "wells") {
        if (gesture.phase === "press" && gesture.board && gesture.board.cell) trayHold(gesture)
        return
      }
      // Under Board, the tools open from a hold on the board only: a hold on the paper opens nothing.
      if (gesture && design === "board" && !gesture.board) return
      if (gesture && gesture.phase === "press") {
        gesture.phase = "menu"
        gesture.menu = {center: gesture.start, lane: null, entered: null, stack: null, trail: [gesture.start], swatch: corner(gesture.start), page: design === "compass" ? COMPASS_RING : 0}
        // A hold on a box of the board sets its brush at once, with no ring.
        const box = gesture.board ? gesture.board.box : undefined
        if (box !== undefined) {
          const one = brushes[box] || {width, alpha}
          Object.assign(gesture.menu, {entered: {at: gesture.start, base: one.width, alpha: one.alpha, width: true, box}, value: one.width, alpha: one.alpha})
        }
        draw()
      }
    }, well ? TRAY.hold : HOLD)
  })

  listen("pointermove", e => {
    if (!gesture || e.pointerId !== gesture.id) return
    const p = point(e)
    feel(e, false)
    gesture.at = p
    // Safari gives a pen the same pressure for the first 12 to 30 ms of a
    // contact, before it has a measure: 0.08 on Anna's pen. The contact
    // starts from its first real pressure, and the points before it take it.
    if (gesture.placeholder !== null && e.pressure !== gesture.placeholder) {
      gesture.placeholder = null
      gesture.press = gesture.pressed = pressOf(e)
      if (presses) for (const q of gesture.stroke ? gesture.stroke.points : gesture.points) q.w = pressWidth(gesture.press)
    }
    // The pressure follows the pen slowly, so the width of the brush does not tremble.
    if (gesture.placeholder === null) gesture.press += (pressOf(e) - gesture.press) * (1 - Math.exp(-Math.max(0, e.timeStamp - gesture.time) / WET.calm))
    gesture.time = e.timeStamp
    if (presses && e.pointerType === "pen") p.w = pressWidth(gesture.press)
    if (gesture.phase === "press" && dist(p, gesture.start) > SLOP) {
      clearTimeout(gesture.timer)
      gesture.phase = !gesture.board ? (gesture.finger ? "grab" : "draw") : gesture.finger || gesture.board === "grip" ? "carry" : gesture.board === "paint" ? "smear" : "idle"
      if (gesture.phase === "carry") placeBoard(board.x + p.x - gesture.start.x, board.y + p.y - gesture.start.y)
      else if (gesture.phase === "smear" && tool === "eraser") {
        gesture.rubs = true
        rub(gesture.start, p)
      } else if (gesture.phase === "smear") {
        gesture.brush = {color: paintAt(gesture.start) || shown(inkColor())}
        dab(gesture.brush, gesture.start)
        smear(gesture.brush, gesture.start, p)
      } else if (gesture.finger) grabs(gesture, p)
      else if (tool === "eraser") erase(gesture.start, p)
      else if (wets()) {
        gesture.wet = true
        wetStroke(gesture, gesture.start, gesture.start)
        wetStroke(gesture, gesture.start, p)
      } else {
        gesture.stroke = newStroke([...gesture.points, p])
        strokes.push(gesture.stroke)
      }
    } else if (gesture.phase === "draw") {
      if (tool === "eraser") erase(gesture.last, p)
      else if (gesture.wet) wetStroke(gesture, gesture.last, p)
      else gesture.stroke.points.push(p)
    } else if (gesture.phase === "carry") {
      placeBoard(board.x + p.x - gesture.last.x, board.y + p.y - gesture.last.y)
    } else if (gesture.phase === "smear") {
      if (gesture.rubs) rub(gesture.last, p)
      else smear(gesture.brush, gesture.last, p)
    } else if (gesture.phase === "menu") {
      navigate(gesture.menu, p)
    } else if (gesture.phase === "grab") {
      if (gesture.scrolls) window.scrollBy(0, gesture.clientY - e.clientY)
      else if (gesture.holds) moves(p.x - gesture.last.x, p.y - gesture.last.y)
    } else if (gesture.phase === "press") {
      gesture.points.push(p)
    }
    gesture.last = p
    gesture.pressed = gesture.press
    gesture.clientY = e.clientY
    draw()
  })

  const ends = e => {
    if (!gesture || e.pointerId !== gesture.id) return
    clearTimeout(gesture.timer)
    clearInterval(gesture.repeat)
    if (gesture.phase === "menu") choose(gesture.menu)
    // The lift of a stroke on the board takes the paint under the pen, or else the paint of the brush.
    if (gesture.phase === "smear" && !gesture.rubs) pick(copy(paintAt(gesture.at) || gesture.brush.color), null)
    if (gesture.phase === "press" && e.type === "pointerup") {
      if (gesture.board) boardTap(gesture)
      // Under Board, a finger tap on the paper hides the board, or shows it. With a selection, it clears the selection first.
      else if (gesture.finger && floats() && !selection.size) board.hidden = !board.hidden
      else if (gesture.finger && floats()) selection = new Set()
      else if (gesture.finger) taps(gesture.start)
      else if (tool === "eraser") erase(gesture.start, gesture.start)
      else if (wets()) wetStroke(gesture, gesture.start, gesture.start)
      else if (tool === "ink") strokes.push(newStroke(mark(gesture.points)))
    }
    if (gesture.phase !== "menu" && !gesture.quiet && (changed(gesture.before) || gesture.painted)) {
      if (gesture.painted) gesture.before.paint = gesture.paintBefore
      past.push(gesture.before)
      future = []
      const old = past.length - (large() ? 3 : WET.undo) - 1
      if (old >= 0) delete past[old].paint
    }
    if (gesture.wet) released()
    document.documentElement.classList.remove("lanes-active")
    gesture = null
    save()
    draw()
  }

  const newStroke = points => ({points, slot: current, color: copy(inkColor()), cell: design === "compass" || design === "wells" ? pickedCell : null, width, alpha, paint: tool === "paint", cuts: []})

  // A tap, or a touch that never moved: a dot needs two points apart to draw.
  const mark = points => (points.some(q => dist(q, points[0]) > 0) ? points : [points[0], {x: points[0].x + 0.01, y: points[0].y}])

  const changed = before => before.length !== strokes.length || strokes.some((s, i) => s !== before[i])

  // A step of the history is a list of strokes, with the paint of the paper
  // when the step changed it. The step back keeps the paint it leaves.
  function travel(from, to) {
    if (!from.length) return
    selection = new Set()
    const step = from.pop(), back = strokes.slice()
    if (step.paint) {
      back.paint = copyPaint()
      setPaint(step.paint)
    }
    to.push(back)
    strokes = step.slice()
  }
  const undo = () => travel(past, future)
  const redo = () => travel(future, past)

  // iPadOS selects the text around a long touch unless the touch is stopped.
  listen("touchstart", e => e.preventDefault(), {passive: false})
  listen("pointerup", ends)
  listen("pointercancel", ends)
  listen("contextmenu", e => e.preventDefault())

  const point = e => {
    const box = inkCanvas.getBoundingClientRect()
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
    save()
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
    if (paper.any) wipe(a, b)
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
        if (q.w !== undefined) point.w = mix(from.w ?? 1, q.w, k / n)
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


  // The first selector of a free lane: the hue, from the lane's color. Its
  // inner edge crosses the lane at the edge of the dead zone, where the
  // finger enters, so a move to the side stays in the ring.
  function first(center, lane, t = ENTER) {
    const dir = laneDir(lane)
    return {apex: add(center, scale(dir, t - APEX)), dir, param: "h", base: shown(slots[itemOf(0, lane).slot])}
  }

  function navigate(menu, p) {
    menu.trail.push(p)
    if (menu.well !== undefined && wellMove(menu, p)) return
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
        menu.entered = {lane: menu.lane, at: p, base: width, alpha, width: true}
        menu.value = width
        menu.alpha = alpha
        return
      }
      menu.stack = free(item) && design !== "mix" ? [first(menu.center, menu.lane)] : null
      if (item && item.hue !== undefined) {
        menu.stack = null
        // A Teacher color stays a cell, so each reader's theme gives its color.
        if (r > STROKE && !PALETTES[paletteChoice].dark) {
          menu.entered = {lane: menu.lane, at: p, compass: true}
          const color = colorsOf(paletteChoice)[item.hue]
          const group = PALETTES[paletteChoice].notches ? startStep(color) : {color}
          menu.stack = [{node: add(menu.center, scale(laneDir(menu.lane), HOP)), level: 1, pick: item.hue, ...group}]
          menu.value = compass(menu.stack, p)
        }
        return
      }
      if (item && item.slot !== undefined && r >= ENTER) {
        menu.entered = {lane: menu.lane, at: p, base: null, mix: design === "mix"}
        menu.value = null
        if (design === "mix") menu.stack = [mixRing(p, shown(slots[item.slot]))]
        else if (menu.stack) menu.stack = [first(menu.center, menu.lane)]
      }
      return
    }
    const e = menu.entered
    if (e.width) {
      menu.value = stepWidth(e.base, Math.trunc((e.at.y - p.y) / (DOUBLE / 4)))
      const dx = p.x - e.at.x, past = Math.sign(dx) * Math.max(0, Math.abs(dx) - FADE.dead)
      menu.alpha = Math.round(clamp(e.alpha + Math.trunc(past / FADE.step) * FADE.by, FADE.least, 1) * 100) / 100
      return
    }
    if (!menu.stack) return
    if (e.compass) {
      menu.value = compass(menu.stack, p)
      return
    }
    menu.value = e.mix ? mixes(menu.stack, p) : rings(menu.stack, p)
    if (menu.stack.length === 1 && dist(p, e.at) < KEEP) menu.value = null
    // Inside the circle of a well, the well keeps its color.
    if (e.well !== undefined && menu.stack.length === 1 && inRing(menu.stack[0], p).forward < 0) menu.value = null
  }

  // Mix: a ring on the blob, with the colors to add around it. The blobs are
  // those the lanes hold when the ring opens, the lane's own blob too, so a
  // move to it goes back to the blob. A left hand mirrors the ring.
  function mixRing(center, base) {
    const tube = color => ({color, tube: true})
    const list = [tube(WHITE), ...slots.map(slot => ({color: shown(slot)})), tube(BLACK), ...TUBES.map(tube)]
    return {center, base, sources: list.map((_, i) => ({...list[hand === "left" ? (12 - i) % 12 : i]}))}
  }

  // The color under the finger: the blob in the center, then more of the
  // color of that direction with the distance. Past the outer edge the blob
  // is that color, and the next ring opens on the edge. No move unmixes.
  function mixes(stack, p) {
    for (;;) {
      const ring = stack[stack.length - 1]
      const v = sub(p, ring.center), r = Math.hypot(v.x, v.y)
      if (r < MIX.inner) return ring.base
      const source = ring.sources[mixSector(v)]
      if (r <= MIX.outer) return blend(ring.base, source.color, touch(r))
      stack.push(mixRing(add(ring.center, scale(unit(v), MIX.outer)), source.color))
    }
  }

  // Compass: a stroke counts past STROKE, and the next group opens on the
  // hexagon it reached. A stroke back is a stroke like the others: it takes
  // the color shown behind, so left then right lands between two colors.
  // A stroke into an empty cell of Steps changes nothing and opens no group.
  function compass(stack, p) {
    for (;;) {
      const top = stack[stack.length - 1]
      if (dist(p, top.node) <= STROKE) break
      const pick = compassSector(sub(p, top.node))
      const next = nextOf(top, pick)
      if (!next) break
      stack.push({node: add(top.node, scale(compassDir(pick), HOP)), level: top.level + 1, pick, ...next})
    }
    const top = stack[stack.length - 1]
    const cell = compassCell(top.node, p)
    return (cell !== null && nextOf(top, cell)?.color) || top.color
  }

  // The colors of a group: from the ladder of All colors, or by the notches of Steps.
  const nextOf = (group, i) => (group.notch ? stepNext(group, i) : {color: compassNext(group, i)})

  // Rings: where the finger is in a ring.
  function inRing(ring, p) {
    const v = sub(p, ring.apex)
    const r = Math.hypot(v.x, v.y)
    const a = Math.atan2(cross(ring.dir, v), dot(ring.dir, v))
    return {forward: r - APEX, a, unit: scale(v, 1 / r)}
  }

  function inside(ring, p) {
    const at = inRing(ring, p)
    return at.forward >= 0 && at.forward < DEPTH - 6
  }

  // The ring after this one, from where the finger would leave it.
  function after(ring, at) {
    const dir = turned(ring.dir, at.a)
    const exit = add(ring.apex, scale(dir, APEX + DEPTH))
    return {apex: sub(exit, scale(dir, APEX)), dir, param: next(ring.param), base: ringValue(ring, at.a)}
  }


  // Out of a ring keeps its value and opens the next. Back through the
  // inner edge of a ring, into the ring before it, takes that one up again;
  // where two rings cross, the newer one wins.
  function rings(stack, p) {
    for (;;) {
      const ring = stack[stack.length - 1]
      const at = inRing(ring, p)
      if (at.forward > DEPTH) stack.push(after(ring, at))
      else if (stack.length > 1 && at.forward < 0 && inside(stack[stack.length - 2], p)) stack.pop()
      else return at.forward < 0 ? ring.base : ringValue(ring, at.a)
    }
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
      const text = tray.wells[0] && tray.wells[0].color
      if (text && text.c === 0 && text.l === TEXT[before]) setWell(0, {color: {...text, l: TEXT[theme]}})
      remember({theme})
    } else if (item === "paper") {
      setPaper(paperKind === "wet" ? "strokes" : "wet")
    } else if (item === "form") {
      form = form === "smooth" ? "hexagons" : "smooth"
      remember({form})
    } else {
      hand = hand === "right" ? "left" : "right"
      remember({hand})
    }
  }

  function pick(color, cell) {
    loaded = null
    picked = color
    pickedCell = cell
    if (tool === "eraser") tool = "ink"
  }

  // A cell of a palette with a light and a dark ring keeps its place, so a
  // stroke follows the theme.
  function pickCell(palette, choice) {
    pick(colorsOf(palette)[choice], PALETTES[palette].dark ? {palette, choice} : null)
  }

  // The lift: in a lane, it chooses the lane. In a selector, it keeps the
  // color the finger reached, and the lane keeps it for the next time.
  function choose(menu) {
    // The ring of a well: a lift with no move is a tap, Clear empties the
    // well, and an option of More goes on the well and the pen, or off the well.
    if (menu.well !== undefined && !(menu.entered && menu.entered.width)) {
      if (menu.more) {
        const option = menu.lane === null ? null : moreOption(menu.lane)
        if (!option) return
        const [key, value] = Object.entries(option)[0], had = tray.wells[menu.well] && tray.wells[menu.well][key]
        setWell(menu.well, {[key]: had === value ? undefined : value})
        if (had !== value) take(option)
      } else if (menu.lane === "clear") tray.wells[menu.well] = null
      else if (menu.value) {
        setWell(menu.well, {color: copy(shown(menu.value))})
        pick(copy(shown(menu.value)), null)
      } else if (dist(gesture.at, menu.entered.at) < KEEP) trayTap(gesture)
      return
    }
    if (menu.entered) {
      const e = menu.entered
      if (e.width) {
        width = menu.value
        alpha = menu.alpha
        brush = e.box ?? null
        if (brush !== null) brushes[brush] = {width, alpha}
        if (e.well !== undefined) setWell(e.well, {brush: {width, alpha}})
        return
      }
      if (e.compass) { pick(shown(menu.value), null); return }
      const slot = itemOf(0, e.lane).slot
      current = slot
      picked = null
      loaded = null
      if (tool === "eraser") tool = "ink"
      if (menu.stack && menu.value) slots[slot] = {...slots[slot], ...shown(menu.value)}
      return
    }
    if (menu.lane === null) return
    const item = itemOf(menu.page, menu.lane)
    if (!item || opensRing(item) || isSwitch(item)) return
    if (item.board || item.wells) board.hidden = false
    if (item.wells) {
      beforeWells = design
      design = "wells"
      remember({design})
      showWells()
    } else if (item.lanes || item.mix || item.board) { design = item.mix ? "mix" : item.board ? "board" : "rings"; remember({design}) }
    else if (item.palette !== undefined) {
      paletteChoice = item.palette
      design = "compass"
      remember({design, palette: paletteChoice})
    } else if (item.hue !== undefined) pickCell(paletteChoice, item.hue)

    else if (item.slot !== undefined) {
      current = item.slot
      picked = null
      loaded = null
      if (tool === "eraser") tool = "ink"
    } else act(item)
  }

  // ── Drawing ──────────────────────────────────────────────────────────────

  function draw() {
    const box = inkCanvas.getBoundingClientRect()
    ink.clearRect(0, 0, box.width, box.height)
    ink.fillStyle = theme === "dark" ? "#3a3a3f" : "#d9d9d9"
    for (let x = 12; x < box.width; x += 24) for (let y = 12; y < box.height; y += 24) ink.fillRect(x, y, 1, 1)
    if (paper.any) {
      if (paper.box) {
        const [x0, y0, x1, y1] = paper.box
        paper.picture.getContext("2d").putImageData(paper.pixels, 0, 0, x0, y0, x1 - x0 + 1, y1 - y0 + 1)
        paper.box = null
      }
      ink.imageSmoothingEnabled = true
      ink.drawImage(paper.picture, 0, 0, paper.cols * WET.cell, paper.rows * WET.cell)
    }
    ink.lineCap = "round"
    ink.lineJoin = "round"
    strokes.filter(s => s.paint).forEach(fill)
    const line = (surface, s) => {
      surface.globalAlpha = s.alpha ?? 1
      surface.strokeStyle = css(colorOf(s))
      surface.lineWidth = s.width
      surface.beginPath()
      s.points.forEach((p, i) => (i ? surface.lineTo(p.x, p.y) : surface.moveTo(p.x, p.y)))
      surface.stroke()
    }
    // A stroke drawn with pressure has a width at each point, as a share of
    // its own width. Its pieces overlap, so a transparent one goes on the
    // layer first.
    const pieces = (surface, s) => {
      surface.strokeStyle = css(colorOf(s))
      surface.lineCap = "round"
      for (let k = 1; k < s.points.length; k++) {
        const a = s.points[k - 1], b = s.points[k]
        surface.lineWidth = Math.max(0.5, (s.width * ((a.w ?? 1) + (b.w ?? 1))) / 2)
        surface.beginPath()
        surface.moveTo(a.x, a.y)
        surface.lineTo(b.x, b.y)
        surface.stroke()
      }
    }
    strokes.filter(s => !s.paint).forEach(s => {
      if (s.points[0].w === undefined) return line(ink, s)
      if ((s.alpha ?? 1) === 1) { ink.globalAlpha = 1; return pieces(ink, s) }
      clearLayer()
      pieces(lctx, s)
      layDown(s.alpha)
    })
    ink.globalAlpha = 1
    if (design === "wells" && !board.hidden) drawTray()
    else if (design === "board" && !board.hidden) drawBoard()
    else boardCanvas.style.display = "none"
    const menu = gesture && gesture.phase === "menu" ? gesture.menu : null
    const ratio = devicePixelRatio || 1
    ctx.setTransform(ratio, 0, 0, ratio, box.left * ratio, box.top * ratio)
    ctx.clearRect(-box.left, -box.top, innerWidth, innerHeight)
    ctx.save()
    ctx.beginPath()
    ctx.rect(0, 0, box.width, box.height)
    ctx.clip()
    drawSelection()
    ctx.restore()
    if (menu) drawMenu(menu)
    else if (gesture && !gesture.finger && tool === "eraser") {
      ctx.beginPath()
      ctx.arc(gesture.at.x, gesture.at.y, Math.max(width / 2, 3), 0, 2 * Math.PI)
      ctx.lineWidth = 1
      ctx.strokeStyle = paperInk()
      ctx.stroke()
    }
    showSettings()
    now.innerHTML = `<span style="display:inline-block;width:0.8em;height:0.8em;border-radius:50%;vertical-align:-0.1em;background:${tool === "eraser" ? "#fff;box-shadow:inset 0 0 0 1px #000" : css(inkColor())}"></span> ${tool === "eraser" ? "eraser" : (design === "compass" ? PALETTES[paletteChoice].name : slots[current].name) + (tool === "paint" ? " paint" : "")}, width ${width}${alpha < 1 ? `, ${Math.round(alpha * 100)}%` : ""}${paperKind === "wet" ? `, brush <span style="display:inline-block;width:0.8em;height:0.8em;border-radius:50%;vertical-align:-0.1em;box-shadow:inset 0 0 0 1px #8884;background:${loaded && !loaded.color ? "transparent" : css(loaded ? loaded.color : inkColor())};opacity:${loaded ? (0.15 + 0.85 * loaded.load).toFixed(2) : 1}"></span> ${Math.round((loaded ? loaded.load : 1) * 100)}%` : ""}`
    // On its own line of the bar, so the stage does not move under the pen.
    feeling.textContent = !felt
      ? "pressure: no contact yet"
      : `${felt.type} · pressure ${felt.now.toFixed(2)} · most ${felt.most.toFixed(2)}` + (paperKind === "wet" ? ` · brush ${(width * pressWidth(gesture ? gesture.press : pressOf({pointerType: felt.type, pressure: felt.now}))).toFixed(1)} px · most ${(width * pressWidth(pressOf({pointerType: felt.type, pressure: felt.most}))).toFixed(1)} px` : "")
    hint.textContent = !menu
      ? "hold still, then move · drag to draw"
      : menu.well !== undefined && !menu.entered
        ? "move to an option, then lift"
      : menu.well !== undefined && !menu.entered.width
        ? "move along the circle for the color · the discs clear, set the line, and show more"
      : !menu.entered
        ? (menu.page === COMPASS_RING ? "move into a hue" : menu.page > 0 ? "move to a hexagon, then lift" : "move into a lane")
        : menu.entered.width
          ? "up is wider, down is thinner · left is more transparent"
        : design === "mix"
          ? "move toward a color to add it; farther adds more"
        : design === "compass"
          ? "one stroke for the color, more for finer steps"
          : "the angle picks; go on out to keep it"
  }

  // A filled area, on the layer first, so a cut removes only this area.
  function clearLayer() {
    lctx.save()
    lctx.setTransform(1, 0, 0, 1, 0, 0)
    lctx.clearRect(0, 0, layer.width, layer.height)
    lctx.restore()
  }

  function layDown(alpha = 1) {
    ink.save()
    ink.setTransform(1, 0, 0, 1, 0, 0)
    ink.globalAlpha = alpha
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
    layDown(s.alpha ?? 1)
  }

  // The settings in the bar, each with its icon from the rings.
  let settingsKey = ""
  function showSettings() {
    const list = [design === "compass" ? PALETTES[paletteChoice].symbol : design, ...(design === "rings" || floats() ? [form] : []), hand, theme, paperKind]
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
    span.append(picture, LABELS[name] ?? PALETTES.find(palette => palette.symbol === name).name)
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
    if (item === "palette") return {name: design === "compass" ? PALETTES[paletteChoice].symbol : design}
    if (item.lanes) return {name: "rings", active: design === "rings"}
    if (item.mix) return {name: "mix", active: design === "mix"}
    if (item.board) return {name: "board", active: design === "board"}
    if (item.wells) return {name: "wells", active: design === "wells"}
    if (item.palette !== undefined) {
      const palette = PALETTES[item.palette]
      return {...cell(palette.colors[0], palette.symbol), active: design === "compass" && paletteChoice === item.palette}
    }
    if (item === "hand") return {name: hand}
    if (item === "form") return {name: form}
    if (item === "paper") return {name: paperKind}
    if (item === "theme") return theme === "dark" ? {name: "dark", fill: "#000", ink: "#fff"} : {name: "light"}
    return {
      name: item,
      active: item === (tool === "ink" ? "pen" : tool),
      idle: (item === "undo" && !past.length) || (item === "redo" && !future.length),
    }
  }

  // The ring of a well, with its three options as discs inside the circle.
  // The options contrast with the page, so the eye finds them at once: dark
  // on a light page, light on a dark page, each sign in its own color. More
  // shows its hexagons: an option that the well holds has the accent.
  function drawWellMenu(menu) {
    const e = menu.entered, well = tray.wells[menu.well] || {}
    const look = theme === "dark"
      ? {body: "#ecebe6", ink: "#17171a", edge: "#ffffff", accent: "#1b57c4", on: "#ffffff", clear: "#c2261b", line: "#17171a", more: "#1b57c4"}
      : {body: "#26262b", ink: "#f5f4f0", edge: "#000000", accent: "#ffc94d", on: "#17171a", clear: "#ff7d6e", line: "#ffffff", more: "#8fc4ff"}
    if (menu.more) {
      hexagon(menu.center, CELL + 0.4, 0, look.body)
      for (let i = 0; i < 6; i++) {
        const option = moreOption(i)
        if (!option) continue
        const at = add(menu.center, scale(compassDir(i), HOP))
        const set = option.presses !== undefined ? well.presses === option.presses : well.release === option.release
        hexagon(at, CELL + 0.4, 0, set ? look.accent : look.body, menu.lane === i ? look.edge : null)
        icon(option.release || (option.presses ? "pressure" : "flat"), at.x, at.y, set ? look.on : look.ink)
      }
      return
    }
    if (e.width) return drawWidth(menu.value, e.at, well.color ? css(well.color) : "#000")
    drawSelectors(menu.stack, gesture.at, true)
    if (e.compass || menu.stack.length === 1) {
      for (const {name, at} of menu.options) {
        const on = menu.lane === name
        disc(at.x, at.y, WELL.disc + (on ? 2 : 0), look.body, on ? look.edge : null)
        icon(name === "line" ? "width" : name, at.x, at.y, look[name])
      }
    }
    if (menu.value) drawSwatch(menu.value)
  }

  function drawMenu(menu) {
    if (menu.well !== undefined) return drawWellMenu(menu)
    const c = menu.center
    const e = menu.entered
    ctx.save()
    ctx.globalAlpha = e ? 0.3 : 1
    const flower = isFlower(menu.page)
    const bare = !!e && e.box !== undefined
    const size = bare ? 0 : RINGS[menu.page].length
    if (flower) hexagon(c, CELL + 0.4, 0, "#f4f2ec", "#d9d9d9")
    for (let i = 0; i < size; i++) {
      const on = menu.lane === i
      const item = itemOf(menu.page, i)
      if (!item) continue
      if (item.hue !== undefined) {
        wedge(c, laneAngle(i), css(colorsOf(paletteChoice)[item.hue]), on ? "#000" : null)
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
    if (bare) {}
    else if (!flower) hexagon(c, 18.5, 0, css(inkColor()))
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
  // shows a piece of the next one, where the finger would leave it.
  function drawSelectors(stack, p, entered) {
    if (design === "compass" || (gesture.menu.entered && gesture.menu.entered.compass)) return entered && drawCompass(stack, p)
    if (design === "mix") return drawMix(stack, p)
    const last = stack[stack.length - 1]
    faded(0.3, () => stack.slice(0, -1).forEach(x => drawRing(x, 0, true)))
    drawRing(last)
    if (entered) drawRing(after(last, inRing(last, p)), PEEK)
  }

  // The ring of Mix: each color in bands from the blob to the color itself.
  // Outside the ring, a tube shows as an arc and a blob as a disc. The color
  // under the finger is outlined.
  function drawMix(stack, p) {
    const ring = stack[stack.length - 1], c = ring.center
    const half = MIX_CELL / 2, depth = (MIX.outer - MIX.inner) / MIX_BANDS
    const sector = (i, inner, outer, spread) => {
      const a = -Math.PI / 2 + i * MIX_CELL
      g.beginPath()
      g.arc(c.x, c.y, outer, a - spread, a + spread)
      g.arc(c.x, c.y, inner, a + spread, a - spread, true)
      g.closePath()
    }
    const edge = theme === "dark" ? "#55555c" : "#d9d9d9"
    ring.sources.forEach((source, i) => {
      source.bands ||= Array.from({length: MIX_BANDS}, (_, k) => css(blend(ring.base, source.color, touch(MIX.inner + (k + 0.5) * depth))))
      source.bands.forEach((fill, k) => {
        sector(i, MIX.inner + k * depth, MIX.inner + (k + 1) * depth + 0.4, half + 0.01)
        g.fillStyle = fill
        g.fill()
      })
      if (source.tube) {
        sector(i, MIX.outer + 4, MIX.outer + 11, half - 0.05)
        g.fillStyle = css(source.color)
        g.fill()
        g.lineWidth = 1
        g.strokeStyle = edge
        g.stroke()
      } else {
        const a = -Math.PI / 2 + i * MIX_CELL
        disc(c.x + Math.cos(a) * (MIX.outer + 13), c.y + Math.sin(a) * (MIX.outer + 13), 7, css(source.color))
        g.lineWidth = 1
        g.strokeStyle = edge
        g.stroke()
      }
    })
    disc(c.x, c.y, MIX.inner + 0.4, css(ring.base))
    const v = sub(p, c)
    if (Math.hypot(v.x, v.y) < MIX.inner) return
    sector(mixSector(v), MIX.inner, MIX.outer, half)
    g.lineWidth = 2
    g.strokeStyle = "#000"
    g.stroke()
  }

  // Seven glued hexagons, with the one under the finger outlined. They
  // overlap by a fraction of a pixel, so no seam shows the drawing.
  function drawCompass(stack, p) {
    const top = stack[stack.length - 1]
    const at = i => add(top.node, scale(compassDir(i), HOP))
    hexagon(top.node, CELL + 0.4, 0, css(top.color))
    for (let i = 0; i < 6; i++) {
      const next = nextOf(top, i)
      if (next) hexagon(at(i), CELL + 0.4, 0, css(next.color))
      else hexagon(at(i), CELL - 1, 0, "transparent", "#d9d9d9")
    }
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
    const paper = inkCanvas.getBoundingClientRect()
    ctx.drawImage(layer, paper.left * (devicePixelRatio || 1), paper.top * (devicePixelRatio || 1))
    ctx.restore()
  }

  // A whole circle, or with peek the piece of it ahead. A strength or a
  // lightness ring shows its seam behind as a thin gap, where its top meets
  // its bottom.
  function drawRing(ring, peek, passed) {
    const base = Math.atan2(ring.dir.y, ring.dir.x)
    const reach = peek || Math.PI
    const seam = ring.param !== "h"
    if (cells()) {
      const mid = APEX + DEPTH / 2
      const size = Math.min(DEPTH / 2 - 4, (mid * RING_CELL) / 2 - 1)
      const far = Math.floor(reach / RING_CELL + 1e-9)
      // The hue holds 12 cells, one behind; the others hold 11, and the seam behind.
      for (let k = -Math.min(far, 5); k <= Math.min(far, seam ? 5 : 6); k++) {
        const a = base + k * RING_CELL
        hexagon(add(ring.apex, {x: Math.cos(a) * mid, y: Math.sin(a) * mid}), size, a, css(ringValue(ring, k * RING_CELL)))
      }
    } else {
      const slices = Math.ceil(48 * reach)
      for (let i = 0; i < slices; i++) {
        const a0 = -reach + (2 * reach * i) / slices, a1 = -reach + (2 * reach * (i + 1)) / slices
        g.beginPath()
        g.arc(ring.apex.x, ring.apex.y, APEX + DEPTH, base + a0, base + a1 + 0.01)
        g.arc(ring.apex.x, ring.apex.y, APEX, base + a1 + 0.01, base + a0, true)
        g.closePath()
        g.fillStyle = css(ringValue(ring, (a0 + a1) / 2, false))
        g.fill()
      }
      if (seam && !peek) {
        const back = {x: -Math.cos(base), y: -Math.sin(base)}
        g.beginPath()
        g.moveTo(ring.apex.x + back.x * (APEX - 1), ring.apex.y + back.y * (APEX - 1))
        g.lineTo(ring.apex.x + back.x * (APEX + DEPTH + 1), ring.apex.y + back.y * (APEX + DEPTH + 1))
        g.lineWidth = 3
        g.strokeStyle = theme === "dark" ? "#17171a" : "#fbfaf7"
        g.stroke()
      }
    }
    if (passed) return
    // A whole circle has its label behind, outside the ring.
    const a = peek ? base - reach - 0.12 : base + Math.PI, at = peek ? APEX + DEPTH / 2 : APEX + DEPTH + 12
    label(ring.apex.x + Math.cos(a) * at, ring.apex.y + Math.sin(a) * at + 4, NAMES[ring.param])
  }



  function icon(name, x, y, ink = "#000") {
    if (name === "rings") name = "R"
    if (name === "mix") name = "M"
    if (name === "board") name = "B"
    if (name === "wells") name = "W"
    g.save()
    g.translate(x, y)
    g.fillStyle = g.strokeStyle = ink
    g.lineWidth = 1.5
    g.lineCap = "round"
    if (SYMBOLS[name]) {
      const shape = new Path2D(SYMBOLS[name].d)
      if (SYMBOLS[name].line) g.stroke(shape)
      else g.fill(shape, "evenodd")
    } else if (name === "light" || name === "dark") {
      g.beginPath(); g.arc(0, 0, 7, 0, 2 * Math.PI); g.stroke()
      g.beginPath(); g.arc(0, 0, 7, -Math.PI / 2, Math.PI / 2); g.closePath(); g.fill()
    } else if (name === "pressure") {
      g.beginPath(); g.moveTo(-8, 0); g.quadraticCurveTo(0, -1, 8, -4); g.lineTo(8, 4); g.quadraticCurveTo(0, 1, -8, 0); g.fill()
    } else if (name === "flat") {
      g.fillRect(-8, -1.5, 16, 3)
    } else if (name === "clear") {
      g.beginPath(); g.moveTo(-5.5, -5.5); g.lineTo(5.5, 5.5); g.moveTo(5.5, -5.5); g.lineTo(-5.5, 5.5); g.stroke()
    } else if (name === "keep" || name === "refill") {
      const drop = () => { g.beginPath(); g.moveTo(0, -8); g.bezierCurveTo(7, 0, 6, 7, 0, 7); g.bezierCurveTo(-6, 7, -7, 0, 0, -8) }
      if (name === "keep") {
        g.save(); drop(); g.clip(); g.fillRect(-8, 1, 16, 8); g.restore()
        drop(); g.stroke()
      } else {
        g.translate(-3, 0); drop(); g.fill()
        g.beginPath(); g.moveTo(5, -5); g.lineTo(11, -5); g.moveTo(8, -8); g.lineTo(8, -2); g.stroke()
      }
    } else if (name === "clean") {
      g.beginPath(); g.moveTo(0, -8); g.bezierCurveTo(7, 0, 6, 7, 0, 7); g.bezierCurveTo(-6, 7, -7, 0, 0, -8); g.stroke()
    } else if (name === "wet") {
      g.beginPath(); g.moveTo(0, -8); g.bezierCurveTo(7, 0, 6, 7, 0, 7); g.bezierCurveTo(-6, 7, -7, 0, 0, -8); g.fill()
    } else if (name === "strokes") {
      g.beginPath(); g.moveTo(-8, 2); g.bezierCurveTo(-4, -8, 2, 8, 8, -2); g.stroke()
    } else if (name === "smooth") {
      g.beginPath(); g.arc(0, 0, 6.5, 0, 2 * Math.PI); g.fill()
    } else if (name === "hexagons") {
      g.beginPath()
      for (let i = 0; i < 6; i++) g.lineTo(Math.cos((i * Math.PI) / 3) * 7.5, Math.sin((i * Math.PI) / 3) * 7.5)
      g.closePath(); g.stroke()
    } else if (name === "right" || name === "left" || name.length === 1) {
      g.font = name.length === 1 ? "bold 15px ui-monospace, monospace" : "13px ui-monospace, monospace"
      g.textAlign = "center"
      g.textBaseline = "middle"
      g.fillText(name === "right" ? "R" : name === "left" ? "L" : name, 0, 1)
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
  // from its corner to hold the line. The Line of a well shows it under the
  // pen instead: the line stays where the pen touched Line, in the well's color.
  function drawWidth(value, at, color = "#000") {
    const box = inkCanvas.getBoundingClientRect()
    // The panel grows with the line up to GAUGE.most, and then cuts it.
    const w = Math.max(GAUGE.w, Math.min(value, GAUGE.most) + 60)
    const h = Math.max(GAUGE.h, Math.min(value, GAUGE.most) + 44)
    const x = at ? at.x - w / 2 : hand === "right" ? GAUGE.margin : box.width - w - GAUGE.margin
    const y = at ? at.y - (h - 18) / 2 - 2 : GAUGE.margin
    const mid = y + (h - 18) / 2 + 2
    ctx.fillStyle = "#fff"
    ctx.strokeStyle = "#d9d9d9"
    ctx.lineWidth = 1
    ctx.beginPath()
    ctx.roundRect(x, y, w, h, 8)
    ctx.fill()
    ctx.stroke()
    const fade = gesture.menu.alpha
    ctx.strokeStyle = color
    ctx.lineWidth = value
    ctx.lineCap = "round"
    const inset = 22 + value / 2
    ctx.save()
    ctx.beginPath()
    ctx.roundRect(x + 1, y + 1, w - 2, h - 20, 7)
    ctx.clip()
    ctx.globalAlpha = fade
    ctx.beginPath(); ctx.moveTo(x + Math.min(inset, w / 2), mid); ctx.lineTo(x + Math.max(w - inset, w / 2 + 0.01), mid); ctx.stroke()
    ctx.restore()
    ctx.font = "12px ui-monospace, monospace"
    ctx.fillStyle = "#000"
    ctx.textAlign = "center"
    ctx.fillText(`width ${shortWidth(value)}${fade < 1 ? ` · ${Math.round(fade * 100)}%` : ""}`, x + w / 2, y + h - 10)
  }

  // The place of the color's preview, fixed while the lanes are open: far
  // from the center, on the side away from the hand, up or down where the
  // stage has room.
  function corner(center) {
    const box = inkCanvas.getBoundingClientRect()
    const x = center.x + (hand === "right" ? -SWATCH.x : SWATCH.x)
    const y = center.y + (center.y > box.height / 2 ? -SWATCH.y : SWATCH.y)
    return {x: clamp(x, 38, box.width - 90), y: clamp(y, 30, box.height - 30)}
  }

  // The color, and a short line of ink in it.
  function drawSwatch(color) {
    const {x, y} = gesture.menu.swatch
    ctx.fillStyle = theme === "dark" ? "rgba(35,35,39,0.92)" : "rgba(255,255,255,0.92)"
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

  // The try over the whole window, so no page moves under the hand. The page
  // behind does not scroll. Escape leaves it, and a reload too.
  const fullButton = root.querySelector(".lanes__full")
  const setFull = on => {
    root.classList.toggle("lanes--full", on)
    document.documentElement.classList.toggle("lanes-full", on)
    fullButton.textContent = on ? "leave the full window" : "full window"
  }
  fullButton.addEventListener("click", () => setFull(!root.classList.contains("lanes--full")))
  document.addEventListener("keydown", e => { if (e.key === "Escape") setFull(false) })
  setFull(false)
  const fineButton = root.querySelector(".lanes__fine")
  const showFine = () => { fineButton.textContent = fine ? "paint: screen pixels" : "paint: cells of 2 px" }
  fineButton.addEventListener("click", () => {
    fine = !fine
    remember({fine})
    rescalePaper(cellSize())
    showFine()
    save()
    draw()
  })
  showFine()
  // W enters Wells with its tray. A second click shows a hidden tray, or else goes back to the palette before.
  const wellsButton = root.querySelector(".lanes__wells")
  let beforeWells = "rings"
  const showWells = () => wellsButton.classList.toggle("on", design === "wells")
  wellsButton.addEventListener("click", () => {
    if (design !== "wells") {
      beforeWells = design
      design = "wells"
      board.hidden = false
    } else if (board.hidden) board.hidden = false
    else design = beforeWells
    remember({design})
    showWells()
    save()
    draw()
  })
  showWells()
  root.querySelector(".lanes__reset").addEventListener("click", () => {
    board.x = board.fx = null
    board.hidden = false
    reset()
    save()
  })
  new ResizeObserver(resize).observe(inkCanvas)
  // The rings and the board are fixed in the window, so a scroll draws them again at the paper.
  let scrolled = false
  addEventListener("resize", resize)
  addEventListener("scroll", () => {
    if (scrolled) return
    scrolled = true
    requestAnimationFrame(() => { scrolled = false; draw() })
  }, {passive: true, capture: true})
  reset()
  restore()
  resize()
}

// ── Rules for the six colors of a Compass group ─────────────────────────────

const toLab = c => ({l: c.l, a: c.c * Math.cos((c.h * Math.PI) / 180), b: c.c * Math.sin((c.h * Math.PI) / 180)})
const fromLab = q => {
  const l = clamp(q.l, DARK, LIGHT)
  const h = ((Math.atan2(q.b, q.a) * 180) / Math.PI + 360) % 360
  return {l, c: fit(l, clamp(Math.hypot(q.a, q.b), 0, 0.37), h), h}
}
// A move in the box: l moves the tone, c the share and h the hue. A move of
// strength keeps the lightness; the others keep the other two values.
function moveAxes(color, move, k) {
  let q = toBox(color)
  if (move.c) q = withShare(q, clamp(q.s + move.c * k, 0, 1))
  return fromBox({h: (q.h + (move.h || 0) * k + 360) % 360, s: q.s, t: clamp(q.t + (move.l || 0) * k, 0, 1)})
}
function moveLab(color, move, k) {
  const q = toLab(color)
  return fromLab({l: q.l + (move.l || 0) * k, a: q.a + (move.a || 0) * k, b: q.b + (move.b || 0) * k})
}
function halfway(color, target) {
  const p = toLab(color), q = toLab(target)
  return fromLab({l: mix(p.l, q.l, 0.5), a: mix(p.a, q.a, 0.5), b: mix(p.b, q.b, 0.5)})
}
const SMALL = [{l: 0.05}, {c: 0.125}, {h: 15}, {l: -0.05}, {c: -0.125}, {h: -15}]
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
  {name: "Halving ladder", text: "The rule of Compass. The same pairs of moves as Halved axes. The first stroke moves half the tone, the whole strength or 36° of hue, and each next stroke half as far.", next: (c, i, d) => compassNext({level: d, color: c}, i)},
  {name: "Tones then halves", text: "The first stroke of this rule gives the six fixed tones of the hue. Then each stroke follows Halved axes.", next: (c, i, d, hue) => (d === 1 ? compassColor(hue, ...SHADES[i]) : moveAxes(c, FINE[i], 2 ** (1 - d)))},
  {name: "Halved axes", text: "Each pair of opposite cells moves one value: up and down the lightness, upper right and lower left the strength, lower right and upper left the hue. Each stroke moves half as far.", next: (c, i, d) => moveAxes(c, FINE[i], 2 ** -d)},
  {name: "Small fixed axes", text: "The same pairs, with one small step that never changes: a twentieth of the tone, an eighth of the full strength, 15° of hue.", next: (c, i) => moveAxes(c, SMALL[i], 1)},
  {name: "Golden axes", text: "The same pairs, but each stroke moves 0.618 as far as the stroke before. Steps shrink more slowly than with halves, and a zigzag does not fall on a color it had.", next: (c, i, d) => moveAxes(c, FINE[i], 0.618 ** d)},
  {name: "Opponent colors", text: "Each pair moves one axis of Oklab: up and down the lightness, upper right redder and lower left greener, lower right yellower and upper left bluer. A direction means the same thing on every hue. Each stroke moves half as far.", next: (c, i, d) => moveLab(c, OPPONENT[i], 2 ** -d)},
  {name: "Halfway to an anchor", text: "Each cell goes halfway to a target: white, the strongest color of this hue, the hue 60° on, black, the grey of this lightness, the hue 60° back. The step gets smaller only near a target.", next: (c, i) => halfway(c, anchors(c)[i])},
  {name: "Shades only", text: "The rule of the second stroke, repeated: lighter or darker, and stronger or weaker on the sides. Each stroke moves half as far. The hue never changes.", next: (c, i, d) => moveAxes(c, {l: SHADES[i][1] * 0.18, c: SHADES[i][0] * 0.36}, 2 ** -d)},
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
  let hue = 3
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
const LAB_MIN = {l: DARK, a: -0.4, b: -0.4} // the corner of the grid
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
    for (let l = LAB_MIN.l; l <= LIGHT; l += step) for (let a = LAB_MIN.a; a <= 0.4; a += step) for (let b = LAB_MIN.b; b <= 0.4; b += step) {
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
  const y0 = size + 6, rowsTall = Math.ceil((LIGHT - LAB_MIN.l) / BLOCK)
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

// The colors a picker reaches, counted and laid out for a map.
function collect() {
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
  const score = () => ({paths, colors: seen.size, coverage: covered.size / blocks.size, repeats: 1 - seen.size / paths})
  return {take, score, top, side, greys}
}

function reachOf(rule, onLevel, starts = HUES.map((_, hue) => compassColor(hue, 0, 0))) {
  const {take, score, top, side, greys} = collect()
  let frontier = starts.map((color, hue) => ({color, hue}))
  frontier.forEach(f => take(f.color))
  for (let n = 1; n <= STROKES; n++) {
    frontier = frontier.flatMap(f => [0, 1, 2, 3, 4, 5].map(i => ({color: rule.next(f.color, i, n, f.hue), hue: f.hue})))
    frontier.forEach(f => take(f.color))
    onLevel(n, score(), top, side, greys)
  }
}

function reachFigure(title, score, top, side, greys, repeats = true) {
  const figure = document.createElement("figure")
  const canvas = document.createElement("canvas")
  canvas.width = 40 * TOP + SIDE.greyPx + SIDE.gap
  canvas.height = 40 * TOP + 6 + Math.ceil((LIGHT - LAB_MIN.l) / BLOCK) * SIDE.rowPx
  drawReach(canvas, top, side, greys)
  const percent = Math.round(score.coverage * 100)
  const caption = document.createElement("figcaption")
  caption.innerHTML = `<b>${title}</b><span class="reach__bar"><i style="width:${percent}%"></i></span><span>${percent}% covered</span><span>${score.colors.toLocaleString("en")} colors</span>${repeats ? `<span>${Math.round(score.repeats * 100)}% repeat</span>` : ""}`
  figure.append(canvas, caption)
  return figure
}

function measure(rule, tiles) {
  reachOf(rule, (n, score, top, side, greys) => tiles.append(reachFigure(`${n} stroke${n > 1 ? "s" : ""}`, score, top, side, greys)))
}

// ── One gesture, before and after ───────────────────────────────────────────

// The order before the strength became a share: the strength was a chroma,
// the lightness ring kept it, and a value that did not fit was clipped, or
// with Gaps on, kept out.
const BEFORE = {dark: 0.25, light: 0.95, tint: 0.15, tintLight: 0.55}
function aroundBefore(color, param, f, steps) {
  if (steps) f = Math.round(f * steps) / steps
  const c = {...color}
  if (param === "h") {
    c.h = (((color.h + f * 360) % 360) + 360) % 360
    if (color.c < GREY && Math.abs(f) > 0.03) {
      c.c = BEFORE.tint
      c.l = Math.max(color.l, BEFORE.tintLight)
    }
  }
  if (param === "l") c.l = wave(color.l, BEFORE.dark, BEFORE.light, f)
  if (param === "c") c.c = wave(fit(color.l, color.c, color.h), 0, most(color.l, color.h), f)
  return c
}
const PICKERS = {
  before: {name: "Before", around: aroundBefore},
  gaps: {name: "Before, Gaps on", around: aroundBefore, gaps: true},
  now: {name: "Now", around: (color, param, f, steps) => ringPick(color, param, f * 2 * Math.PI, !!steps, false)},
}

// Every color of one gesture through the hue, the strength and the
// lightness, from a start: smooth, or in hexagons of 12 steps for each
// whole turn.
function gesture(picker, from, take, steps = 0, fine = 60) {
  const fs = (whole, each) => (steps ? Array.from({length: 2 * steps + 1}, (_, k) => (k - steps) / steps) : Array.from({length: each + 1}, (_, k) => whole * (k / each - 0.5)))
  const keep = c => !picker.gaps || fits(linear(c.l, c.c, c.h))
  for (const fh of fs(1, 180)) {
    const a = picker.around(from, "h", fh, steps)
    if (!keep(a)) continue
    for (const fc of fs(1, fine)) {
      const b = picker.around(a, "c", fc, steps)
      for (const fl of fs(1, fine)) {
        const c = picker.around(b, "l", fl, steps)
        if (keep(c)) take(shown(c))
      }
    }
  }
}

const GESTURE_STARTS = [
  {name: "dark text", color: {l: TEXT.light, c: 0, h: 0}},
  {name: "the accent", color: {l: 0.534, c: 0.097, h: 224}},
  {name: "a strong yellow", color: {l: 0.873, c: 0.168, h: 91.3}},
]

function mountGestures(root) {
  root.innerHTML = GESTURE_STARTS.map(start => `<section><h4>From ${start.name}</h4><div class="reach__tiles"></div></section>`).join("")
  const jobs = GESTURE_STARTS.flatMap((start, i) => Object.values(PICKERS).map(picker => [start, picker, root.querySelectorAll(".reach__tiles")[i]]))
  const next = () => {
    const job = jobs.shift()
    if (!job) return
    const [start, picker, tiles] = job
    const found = collect()
    gesture(picker, start.color, found.take)
    tiles.append(reachFigure(picker.name, found.score(), found.top, found.side, found.greys, false))
    setTimeout(next)
  }
  setTimeout(next)
}

// ── The symbols of the palettes ─────────────────────────────────────────────

const SYMBOLS = {
  cap: {d: "M0 -5.5L8 -2L0 1.5L-8 -2ZM-4.5 .2V4C-3 6 3 6 4.5 4V.2L0 2.2ZM7 -1.4H8V4H7Z"},
}

const inkOn = color => (color.l > 0.62 ? "#000" : "#fff")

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

// ── The pressure trial ──────────────────────────────────────────────────────

// A trial to learn how a hand presses for a size. Each lane shows one size,
// as a dot or as a line. The person makes dots or draws lines in the lane,
// with the pressure that this size feels like. The page keeps every sample
// of every contact. With the marks hidden, the hand does not adapt to the
// curve of the day.
const TRIAL = {
  base: 12,             // px of the size at the normal pressure
  shares: [1 / 16, 1 / 8, 1 / 4, 1 / 2, 1, 2, 4], // the size of each lane, as a share of the base
  head: 96,             // px of the head of a lane, where its size and its numbers show
  height: 480,          // px of the stage
  ends: 0.15,           // share of a line, at each end, that its pressure does not count
  key: "pressure.trial",
}
const shareText = v => (v < 1 ? `1/${Math.round(1 / v)}` : `${v}`)
const median = list => {
  if (!list.length) return NaN
  const sorted = [...list].sort((a, b) => a - b), mid = sorted.length >> 1
  return sorted.length % 2 ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) / 2
}
// The pressures of a contact that are measures: Safari repeats one value at
// the start, before it has a measure. A contact that never leaves that value
// keeps it.
const realOf = samples => {
  const values = samples.map(q => q[1]), from = values.findIndex(v => v !== values[0])
  return from < 0 ? values : values.slice(from)
}
// The pressure of a contact: the hardest of a dot, and the median of a line
// without its two ends, where the pen lands and lifts.
function trialValue(contact) {
  const real = realOf(contact.samples)
  if (contact.kind !== "line") return Math.max(...real)
  const cut = Math.floor(real.length * TRIAL.ends)
  return median(real.slice(cut, real.length - cut))
}

function mountTrial(root) {
  root.innerHTML = `<div class="trial__bar">
    <button data-do="kind"></button>
    <button data-do="marks"></button>
    <button data-do="undo">remove the last one</button>
    <button data-do="copy">copy the record</button>
    <button data-do="save">download the record</button>
    <button data-do="clear">clear</button>
    <span class="trial__note"></span>
  </div><canvas></canvas><div class="trial__table"></div>`
  const canvas = root.querySelector("canvas")
  const g = canvas.getContext("2d")
  const note = root.querySelector(".trial__note")
  const table = root.querySelector(".trial__table")
  canvas.style.cssText = `display:block;width:100%;height:${TRIAL.height}px;touch-action:none;-webkit-user-select:none;user-select:none;-webkit-touch-callout:none`

  let record = {contacts: []}
  try {
    const kept = JSON.parse(localStorage.getItem(TRIAL.key))
    if (kept && Array.isArray(kept.contacts)) record = kept
  } catch {}
  // A record from before the lines has dots only, and counted the first value: count again.
  for (const c of record.contacts) {
    c.kind ??= "dot"
    c.value = trialValue(c)
  }
  let kind = "line"     // what the person makes now: dots or lines
  let marks = false     // show each mark at the size that the curve of the page gives
  let live = null       // the contact under way
  const keep = () => { try { localStorage.setItem(TRIAL.key, JSON.stringify(record)) } catch {} }
  const whole = () => ({
    what: "pressure trial", version: 2, written: new Date().toISOString(), agent: navigator.userAgent,
    base: TRIAL.base, shares: TRIAL.shares, ends: TRIAL.ends, curve: {...WET.press, lightShare: WET.light, hardShare: WET.hard, calm: WET.calm},
    contacts: record.contacts,
  })

  const box = () => canvas.getBoundingClientRect()
  const laneWidth = () => box().width / TRIAL.shares.length
  const laneOf = x => clamp(Math.floor(x / laneWidth()), 0, TRIAL.shares.length - 1)
  const mine = i => record.contacts.filter(c => c.kind === kind && c.lane === i)
  const noun = () => (kind === "line" ? "lines" : "dots")

  // A line as the page would draw it: the pressure follows the pen slowly, from the first real value.
  function widths(samples) {
    const real = realOf(samples), lead = samples.length - real.length
    let press = real[0], time = samples[0][0]
    return samples.map((q, k) => {
      if (k >= lead) press += (q[1] - press) * (1 - Math.exp(-Math.max(0, q[0] - time) / WET.calm))
      time = q[0]
      return Math.max(TRIAL.base * pressWidth(press), 0.5)
    })
  }

  function mark(c) {
    if (c.kind === "line") {
      const wide = c.marks ? widths(c.samples) : null
      g.strokeStyle = c.marks ? "#000" : "#0e7490"
      g.lineCap = "round"
      for (let k = 1; k < c.samples.length; k++) {
        g.lineWidth = wide ? (wide[k - 1] + wide[k]) / 2 : 1
        g.beginPath()
        g.moveTo(c.samples[k - 1][2], c.samples[k - 1][3])
        g.lineTo(c.samples[k][2], c.samples[k][3])
        g.stroke()
      }
    } else if (c.marks) {
      g.fillStyle = "#000"
      g.beginPath()
      g.arc(c.x, c.y, Math.max(TRIAL.base * pressWidth(trialValue(c)), 0.5) / 2, 0, 2 * Math.PI)
      g.fill()
    } else {
      g.strokeStyle = "#0e7490"
      g.lineWidth = 1
      g.beginPath()
      g.moveTo(c.x - 4, c.y); g.lineTo(c.x + 4, c.y)
      g.moveTo(c.x, c.y - 4); g.lineTo(c.x, c.y + 4)
      g.stroke()
    }
  }

  function draw() {
    const b = box(), ratio = devicePixelRatio || 1
    if (canvas.width !== Math.round(b.width * ratio)) {
      canvas.width = Math.round(b.width * ratio)
      canvas.height = Math.round(TRIAL.height * ratio)
    }
    g.setTransform(ratio, 0, 0, ratio, 0, 0)
    g.clearRect(0, 0, b.width, TRIAL.height)
    const w = laneWidth()
    g.font = "11px ui-monospace, monospace"
    g.textAlign = "center"
    TRIAL.shares.forEach((share, i) => {
      const x = i * w, size = TRIAL.base * share
      g.fillStyle = i % 2 ? "#f6f4ef" : "#fbfaf7"
      g.fillRect(x, 0, w, TRIAL.height)
      g.fillStyle = g.strokeStyle = "#000"
      g.beginPath()
      if (kind === "line") {
        g.lineWidth = size
        g.lineCap = "round"
        g.moveTo(x + w / 2 - 14, 34)
        g.lineTo(x + w / 2 + 14, 34)
        g.stroke()
      } else {
        g.arc(x + w / 2, 34, size / 2, 0, 2 * Math.PI)
        g.fill()
      }
      const values = mine(i).map(c => c.value)
      g.fillStyle = "#6b6b6b"
      g.fillText(`${shareText(share)} · ${size} px`, x + w / 2, 74)
      g.fillText(values.length ? `${values.length} ${noun()} · ${median(values).toFixed(3)}` : `no ${noun().slice(0, -1)}`, x + w / 2, 88)
    })
    g.strokeStyle = "#d9d9d9"
    g.lineWidth = 1
    g.beginPath()
    g.moveTo(0, TRIAL.head + 0.5)
    g.lineTo(b.width, TRIAL.head + 0.5)
    g.stroke()
    record.contacts.filter(c => c.kind === kind).forEach(mark)
    if (live) mark(live)
    root.querySelector('[data-do="kind"]').textContent = kind === "line" ? "now: lines" : "now: dots"
    root.querySelector('[data-do="marks"]').textContent = marks ? `${noun()}: shown with the curve` : `${noun()}: hidden`
    const count = record.contacts.filter(c => c.kind === kind).length
    note.textContent = live
      ? `${live.type} · pressure ${live.samples[live.samples.length - 1][1].toFixed(3)} · ${kind === "line" ? "middle" : "most"} ${trialValue(live).toFixed(3)}`
      : `${count} ${noun()} kept in this browser`
  }

  function showTable() {
    const f = v => (Number.isFinite(v) ? v.toFixed(3) : "")
    const rows = TRIAL.shares.map((share, i) => {
      const values = mine(i).map(c => c.value).sort((a, b) => a - b)
      const quarter = k => (values.length ? values[Math.min(values.length - 1, Math.floor(values.length * k))] : NaN)
      const one = [shareText(share), `${TRIAL.base * share} px`, values.length, f(median(values)), f(quarter(0.25)), f(quarter(0.75)), f(values[0]), f(values[values.length - 1]), values.length ? Math.round(median(mine(i).map(c => c.ms))) : ""]
      return `<tr>${one.map(v => `<td>${v ?? ""}</td>`).join("")}</tr>`
    }).join("")
    const what = kind === "line" ? "Pressure of the middle of a line" : "Hardest pressure of a dot"
    table.innerHTML = `<table><thead><tr><th>Size</th><th>Width</th><th>${kind === "line" ? "Lines" : "Dots"}</th><th>${what}, median</th><th>quarter</th><th>three quarters</th><th>least</th><th>most</th><th>ms</th></tr></thead><tbody>${rows}</tbody></table>`
  }

  const sample = (e, t0, b) => [Math.round(e.timeStamp - t0), Math.round(e.pressure * 1e4) / 1e4, Math.round((e.clientX - b.left) * 10) / 10, Math.round((e.clientY - b.top) * 10) / 10]
  canvas.addEventListener("pointerdown", e => {
    if (e.pointerType === "touch" || live) return
    const b = box(), x = e.clientX - b.left, y = e.clientY - b.top
    if (y < TRIAL.head) return
    try { canvas.setPointerCapture(e.pointerId) } catch {}
    live = {id: e.pointerId, t0: e.timeStamp, kind, lane: laneOf(x), share: TRIAL.shares[laneOf(x)], type: e.pointerType, marks, x: Math.round(x), y: Math.round(y), tilt: [e.tiltX || 0, e.tiltY || 0], samples: [sample(e, e.timeStamp, b)]}
    draw()
  })
  canvas.addEventListener("pointermove", e => {
    if (!live || e.pointerId !== live.id) return
    const all = e.getCoalescedEvents ? e.getCoalescedEvents() : [], b = box()
    // Safari gives some samples twice: keep each time once.
    for (const one of all.length ? all : [e]) {
      const next = sample(one, live.t0, b)
      if (next[0] > live.samples[live.samples.length - 1][0]) live.samples.push(next)
    }
    draw()
  })
  const ends = e => {
    if (!live || e.pointerId !== live.id) return
    const {id, t0, ...contact} = live
    const real = realOf(contact.samples), first = contact.samples[0], last = contact.samples[contact.samples.length - 1]
    let length = 0
    for (let k = 1; k < contact.samples.length; k++) length += Math.hypot(contact.samples[k][2] - contact.samples[k - 1][2], contact.samples[k][3] - contact.samples[k - 1][3])
    record.contacts.push({...contact, at: new Date().toISOString(), ms: Math.round(e.timeStamp - t0), px: Math.round(length), value: trialValue(contact), max: Math.max(...real), median: median(real), first: first[1], end: last[1]})
    live = null
    keep()
    draw()
    showTable()
  }
  canvas.addEventListener("pointerup", ends)
  canvas.addEventListener("pointercancel", ends)
  canvas.addEventListener("touchstart", e => e.preventDefault(), {passive: false})
  canvas.addEventListener("contextmenu", e => e.preventDefault())

  const say = text => { note.textContent = text }
  root.querySelector(".trial__bar").addEventListener("click", e => {
    const what = e.target.dataset.do
    if (!what) return
    if (what === "kind") kind = kind === "line" ? "dot" : "line"
    else if (what === "marks") marks = !marks
    else if (what === "undo") {
      const last = record.contacts.map(c => c.kind).lastIndexOf(kind)
      if (last >= 0) record.contacts.splice(last, 1)
    } else if (what === "clear") {
      if (!confirm(`Remove all the ${noun()} of the trial?`)) return
      record = {contacts: record.contacts.filter(c => c.kind !== kind)}
    }
    keep()
    draw()
    showTable()
    if (what === "copy") {
      const text = JSON.stringify(whole())
      const done = () => say(`copied: ${record.contacts.length} contacts, ${text.length} characters`)
      if (navigator.clipboard) navigator.clipboard.writeText(text).then(done, () => say("the browser refused the copy: use the download"))
      else say("this browser has no clipboard: use the download")
    } else if (what === "save") {
      const link = document.createElement("a")
      link.href = URL.createObjectURL(new Blob([JSON.stringify(whole())], {type: "application/json"}))
      link.download = `pressure-trial-${new Date().toISOString().slice(0, 16).replace(/[:T]/g, "-")}.json`
      link.click()
      say(`downloaded ${link.download}`)
    }
  })

  new ResizeObserver(draw).observe(canvas)
  draw()
  showTable()
}

if (typeof document !== "undefined") {
  document.querySelectorAll(".pressure-trial").forEach(mountTrial)
  document.querySelectorAll(".lanes").forEach(mount)
  document.querySelectorAll(".compass-rules").forEach(mountRules)
  document.querySelectorAll(".gestures").forEach(mountGestures)
  document.querySelectorAll(".widths").forEach(mountWidths)
}

export {blend, startStep, stepNext, NOTCH, HOP, compassColor, compassNext, reachOf, toLab, fit, linear, toShare, toBox, fromBox, shown, most, strongest, ringPick, DARK, LIGHT, FIRST_STEP, HUES, start, TEXT, collect, gesture, PICKERS}
