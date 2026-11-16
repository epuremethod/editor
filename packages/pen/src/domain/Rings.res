// The rings of a color: hue, then strength, then lightness, each a circle
// that the pen moves along, and the short strokes of Compass. Everything
// here is pure: a pen's place in, a color out. The numbers are the Pen
// page's.

type spot = Gesture.spot

let hold = 330
let cell = 18.
let hop = cell *. Math.sqrt(3.)
let strokeAt = hop *. 0.75
let ahead = 12.
let keep = 16.
let double = 36.

/** The thinnest line. */
let thinnest = 0.0625
let leastOpacity = 0.1

let apexBack = 60.
let depth = 56.
/** The turns of a value round a whole circle: the band of hues shows each
 * hue once. */
let turns = 1.
let halfTurn = Math.Constants.pi /. turns
let ringSteps = 12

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
  Math.hypot(sx, sy) < 1. ? None : Some(compassSector(v))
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

let around = (color: Color.t, param, f, stepped) => {
  let f = stepped > 0 ? Math.round(f *. Int.toFloat(stepped)) /. Int.toFloat(stepped) : f
  switch param {
  | H => {
      let h = Float.mod(Float.mod(color.h +. f *. 360., 360.) +. 360., 360.)
      color.c < grey && Math.abs(f) > 0.03
        ? {Color.h, c: tint, l: Math.max(color.l, tintLight)}
        : {...color, h}
    }
  | L => {...color, l: wave(color.l, darkest, lightest, f)}
  | C => {
      let high = Color.fit(color.l, 0.37, color.h)
      {...color, c: wave(Color.fit(color.l, color.c, color.h), 0., high, f)}
    }
  }
}

/** The f closest to the given one where the value fits. */
let nearestFit = (color, param, f, stepped) =>
  switch param {
  | C => f
  | _ => {
      let step = 1. /. (stepped > 0 ? Int.toFloat(stepped) : 720.)
      let from = stepped > 0 ? Math.round(f *. Int.toFloat(stepped)) /. Int.toFloat(stepped) : f
      let ok = x => Color.inRange(around(color, param, x, stepped))
      let found = ref(None)
      let index = ref(0.)
      while found.contents == None && index.contents *. step <= 1. {
        if ok(from +. index.contents *. step) {
          found := Some(from +. index.contents *. step)
        } else if ok(from -. index.contents *. step) {
          found := Some(from -. index.contents *. step)
        }
        index := index.contents +. 1.
      }
      found.contents->Option.getOr(0.)
    }
  }

let valueAt = (color, param, f, stepped, gaps) =>
  around(color, param, gaps ? nearestFit(color, param, f, stepped) : f, stepped)

type ring = {apex: spot, dir: spot, param: param, base: Color.t, reach: float}

let ringCells = (form: string) => form == "hexagons" ? ringSteps : 0

type inRing = {forward: float, a: float, f: float}

let inRing = (ring: ring, p: spot) => {
  let v = sub(p, ring.apex)
  let r = magnitude(v)
  let a = Math.atan2(~y=cross(ring.dir, v), ~x=dot(ring.dir, v))
  {forward: r -. apexBack, a, f: a *. turns /. (2. *. pi)}
}

let insideRing = (ring: ring, p: spot) => {
  let at = inRing(ring, p)
  at.forward >= 0. && at.forward < depth -. 6. && Math.abs(at.a) <= ring.reach
}

let afterRing = (ring: ring, at: inRing, ~form, ~gaps) => {
  let dir = turned(ring.dir, at.a)
  let exit = add(ring.apex, scale(dir, apexBack +. depth))
  {
    apex: sub(exit, scale(dir, apexBack)),
    dir,
    param: nextParam(ring.param),
    base: valueAt(ring.base, ring.param, at.f, ringCells(form), gaps),
    reach: halfTurn,
  }
}

/** The value where the finger is in the rings: out of a ring keeps its
 * value and opens the next, and back through the inner edge goes to the
 * ring before. Answers the new stack and the value. */
let rec rings = (stack: array<ring>, p: spot, ~form, ~gaps): (array<ring>, Color.t) => {
  let last = stack->Array.length - 1
  let ring = stack->Array.getUnsafe(last)
  let at = inRing(ring, p)
  let reach = Math.max(ring.reach, Math.min(pi, Math.abs(at.a) +. halfTurn /. 2.))
  let ring = {...ring, reach}
  let stack = stack->Array.mapWithIndex((one, index) => index == last ? ring : one)
  if at.forward > depth {
    rings([...stack, afterRing(ring, at, ~form, ~gaps)], p, ~form, ~gaps)
  } else if last > 0 && at.forward < 0. && insideRing(stack->Array.getUnsafe(last - 1), p) {
    rings(stack->Array.slice(~start=0, ~end=last), p, ~form, ~gaps)
  } else {
    (stack, at.forward < 0. ? ring.base : valueAt(ring.base, ring.param, at.f, ringCells(form), gaps))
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

let rec compass = (stack: array<group>, p: spot): (array<group>, Color.t) => {
  let top = stack->Array.getUnsafe(stack->Array.length - 1)
  if dist(p, top.at) > strokeAt {
    let pick = compassSector(sub(p, top.at))
    compass(
      [
        ...stack,
        {
          at: add(top.at, scale(compassDir(pick), hop)),
          level: top.level + 1,
          color: compassNext(top, pick),
        },
      ],
      p,
    )
  } else {
    (stack, compassCell(top.at, p)->Option.mapOr(top.color, cell => compassNext(top, cell)))
  }
}
