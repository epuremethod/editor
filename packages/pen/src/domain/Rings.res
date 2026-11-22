// The rings of a color: hue, then strength, then lightness, each a circle
// that the pen moves along, and the short strokes of Compass. Everything
// here is pure: a pen's place in, a color out. The numbers are the Pen
// page's.

type spot = Gesture.spot

let hold = 330
let cell = 18.
let hop = cell *. Math.sqrt(3.)
let ahead = 12.
let keep = 16.
let double = 36.

/** The thinnest line. */
let thinnest = 0.0625
let leastOpacity = 0.1

let apexBack = 36.
let depth = 56.
/** The turns of a value round a whole circle: the band of hues shows each
 * hue once. */
let turns = 1.
let halfTurn = Math.Constants.pi /. turns

let grey = 0.02
let tint = 0.15
let tintLight = 0.55
let darkest = 0.25
let lightest = 0.95

type searched = {sl: float, sc: float, sh: float}

let searched = [
  {sl: 0.223, sc: 0.1263, sh: 45.43},
  {sl: 0.1013, sc: 0.0874, sh: 31.92},
  {sl: 0.0607, sc: 0.0641, sh: 20.82},
  {sl: 0.0348, sc: 0.0485, sh: 6.8},
  {sl: 0.0191, sc: 0.0233, sh: 4.},
]

let clamp = (value, low, high) => Math.max(low, Math.min(high, value))
let add = (a: spot, b: spot): spot => {x: a.x +. b.x, y: a.y +. b.y}
let sub = (a: spot, b: spot): spot => {x: a.x -. b.x, y: a.y -. b.y}
let scale = (a: spot, k): spot => {x: a.x *. k, y: a.y *. k}
let dot = (a: spot, b: spot) => a.x *. b.x +. a.y *. b.y
let cross = (a: spot, b: spot) => a.x *. b.y -. a.y *. b.x
let dist = (a: spot, b: spot) => Math.hypot(a.x -. b.x, a.y -. b.y)
let magnitude = (a: spot) => Math.hypot(a.x, a.y)
let unit = (a: spot) => {
  let l = magnitude(a)
  scale(a, 1. /. (l == 0. ? 1. : l))
}
let turned = (u: spot, a): spot => {
  x: u.x *. Math.cos(a) -. u.y *. Math.sin(a),
  y: u.x *. Math.sin(a) +. u.y *. Math.cos(a),
}

/** Flat-top hexagons, with one center on the point. */
let snap = (x, y, r) => {
  let q = 2. /. 3. *. x /. r
  let k = (-.x /. 3. +. Math.sqrt(3.) /. 3. *. y) /. r
  let rq = ref(Math.round(q))
  let rk = ref(Math.round(k))
  let rs = Math.round(-.q -. k)
  let dq = Math.abs(rq.contents -. q)
  let dk = Math.abs(rk.contents -. k)
  let ds = Math.abs(rs +. q +. k)
  if dq > dk && dq > ds {
    rq := -.rk.contents -. rs
  } else if dk > ds {
    rk := -.rq.contents -. rs
  }
  (r *. 1.5 *. rq.contents, r *. Math.sqrt(3.) *. (rk.contents +. rq.contents /. 2.))
}

let hexOffset = (x, y) => {
  let (sx, sy) = snap(x, y, cell)
  Math.hypot(sx, sy)
}

let pi = Math.Constants.pi

let compassDir = (i: int): spot => {
  x: Math.sin(Int.toFloat(i) *. pi /. 3.),
  y: -.Math.cos(Int.toFloat(i) *. pi /. 3.),
}
let compassSector = (v: spot) => {
  let sector = Math.Int.floor(Math.round(Math.atan2(~y=v.x, ~x=-.v.y) /. (pi /. 3.)))
  mod(mod(sector, 6) + 6, 6)
}

/** The direction of the hexagon under p from a center, or none in the
 * center's own hexagon. */
let compassCell = (node: spot, p: spot) => {
  let v = sub(p, node)
  let (sx, sy) = snap(v.x, v.y, cell)
  Math.hypot(sx, sy) < 1. ? None : Some(compassSector({x: sx, y: sy}))
}

// The rings of a color: one value at a time.

type param = H | C | L

let nextParam = param =>
  switch param {
  | H => C
  | C => L
  | L => H
  }

let paramName = param =>
  switch param {
  | H => "hue"
  | C => "strength"
  | L => "lightness"
  }

let wave = (now, lo, hi, f) => {
  let span = hi -. lo
  if span <= 0. {
    lo
  } else {
    let u = clamp(now, lo, hi) -. lo +. f *. 2. *. span
    let cycle = 2. *. span
    let m = Float.mod(Float.mod(u, cycle) +. cycle, cycle)
    lo +. (m <= span ? m : cycle -. m)
  }
}

/** The strongest strength that fits a lightness and a hue. */
let strongest = (l, h) => Color.fit(l, 0.37, h)

/** The strength of a color as a share of the strongest one that fits its
 * lightness and its hue, from 0 to 1. */
let share = (color: Color.t) => {
  let top = strongest(color.l, color.h)
  top <= 0. ? 0. : clamp(Color.fit(color.l, color.c, color.h) /. top, 0., 1.)
}

/** A new hue or a new lightness keeps the share of the strongest strength,
 * so a full color stays full. */
let around = (color: Color.t, param, f) =>
  switch param {
  | H => {
      let h = Float.mod(Float.mod(color.h +. f *. 360., 360.) +. 360., 360.)
      color.c < grey && Math.abs(f) > 0.03
        ? {Color.h, c: tint, l: Math.max(color.l, tintLight)}
        : {...color, h, c: share(color) *. strongest(color.l, h)}
    }
  | L => {
      let l = wave(color.l, darkest, lightest, f)
      {...color, l, c: share(color) *. strongest(l, color.h)}
    }
  | C => {...color, c: wave(share(color), 0., 1., f) *. strongest(color.l, color.h)}
  }

/** The f closest to the given one where the value fits. */
let nearestFit = (color, param, f) =>
  switch param {
  | C => f
  | _ => {
      let step = 1. /. 720.
      let ok = x => Color.inRange(around(color, param, x))
      let found = ref(None)
      let index = ref(0.)
      while found.contents == None && index.contents *. step <= 1. {
        if ok(f +. index.contents *. step) {
          found := Some(f +. index.contents *. step)
        } else if ok(f -. index.contents *. step) {
          found := Some(f -. index.contents *. step)
        }
        index := index.contents +. 1.
      }
      found.contents->Option.getOr(0.)
    }
  }

let valueAt = (color, param, f, gaps) => around(color, param, gaps ? nearestFit(color, param, f) : f)

/** `sense` is 1 when the pen enters the ring moving away from its center,
 * and -1 when it enters moving toward it: the values then turn the other way
 * round the circle, so the right of the pen's path still raises the value. */
type ring = {apex: spot, dir: spot, sense: float, param: param, base: Color.t, reach: float}

/** `a` is the angle of the pen in the ring's sense, and `turn` the angle on
 * the screen. */
type inRing = {forward: float, a: float, turn: float, f: float}

let inRing = (ring: ring, p: spot) => {
  let v = sub(p, ring.apex)
  let r = magnitude(v)
  let turn = Math.atan2(~y=cross(ring.dir, v), ~x=dot(ring.dir, v))
  let a = ring.sense *. turn
  {forward: r -. apexBack, a, turn, f: a *. turns /. (2. *. pi)}
}

/** The ring that a crossing opens. Its center moves the width of the band
 * along the line of the crossing, the way the pen goes, so the circle stays
 * on the same side of the pen. */
let crossed = (ring: ring, at: inRing, ~sense, ~gaps) => {
  let out = turned(ring.dir, at.turn)
  {
    apex: add(ring.apex, scale(out, sense *. depth)),
    dir: out,
    sense,
    param: nextParam(ring.param),
    base: valueAt(ring.base, ring.param, at.f, gaps),
    reach: halfTurn,
  }
}

/** The ring under the pen and the value there. One ring shows at a time.
 * Each crossing of an edge of its band opens a new ring for the next stage,
 * with the value the pen reached as its base: out through the outer edge,
 * or in through the inner edge. */
let rec rings = (ring: ring, p: spot, ~gaps): (ring, Color.t) => {
  let at = inRing(ring, p)
  let reach = Math.max(ring.reach, Math.min(pi, Math.abs(at.a) +. halfTurn /. 2.))
  let ring = {...ring, reach}
  if at.forward > depth {
    rings(crossed(ring, at, ~sense=1., ~gaps), p, ~gaps)
  } else if at.forward < 0. {
    rings(crossed(ring, at, ~sense=-1., ~gaps), p, ~gaps)
  } else {
    (ring, valueAt(ring.base, ring.param, at.f, gaps))
  }
}

// Compass: short strokes across glued hexagons.

type group = {at: spot, level: int, color: Color.t}

/** The color that direction i of a group gives: each direction moves one
 * value. Past the searched strokes, each stroke moves half as far. */
let compassNext = (group: group, i: int) => {
  let count = searched->Array.length
  let step = searched->Array.getUnsafe(Math.Int.min(group.level, count) - 1)
  let k = group.level > count ? Math.pow(2., ~exp=Int.toFloat(count - group.level)) : 1.
  let sign = i < 3 ? 1. : -1.
  let axis = mod(i, 3)
  let dl = axis == 0 ? sign *. step.sl : 0.
  let dc = axis == 1 ? sign *. step.sc : 0.
  let dh = axis == 2 ? sign *. step.sh : 0.
  let l = clamp(group.color.l +. dl *. k, 0.12, 0.98)
  let h = Float.mod(group.color.h +. dh *. k +. 360., 360.)
  ({l, c: Color.fit(l, clamp(group.color.c +. dc *. k, 0., 0.37), h), h}: Color.t)
}

/** The start colors of All colors, clockwise from the top: red, yellow,
 * green, cyan, blue and magenta, each at the full strength of its hue. */
let starts: array<Color.t> = [
  {l: 0.6491, c: 0.2367, h: 27.},
  {l: 0.8863, c: 0.1801, h: 95.},
  {l: 0.8817, c: 0.2226, h: 150.},
  {l: 0.8707, c: 0.1481, h: 200.},
  {l: 0.6065, c: 0.1998, h: 255.},
  {l: 0.6652, c: 0.3033, h: 330.},
]

/** The color of the hexagon in direction i of a group. A hold opens a group
 * at level 0, whatever the well holds: it gives the start colors, so every
 * color stays in reach. The group that a stroke opens from it is at level 1. */
let compassColor = (group: group, i: int) =>
  group.level == 0 ? starts->Array.getUnsafe(mod(i, starts->Array.length)) : compassNext(group, i)

let rec compass = (stack: array<group>, p: spot): (array<group>, Color.t) => {
  let top = stack->Array.getUnsafe(stack->Array.length - 1)
  switch compassCell(top.at, p) {
  | Some(pick) =>
    compass(
      [
        ...stack,
        {
          at: add(top.at, scale(compassDir(pick), hop)),
          level: top.level + 1,
          color: compassColor(top, pick),
        },
      ],
      p,
    )
  | None => (stack, top.color)
  }
}
