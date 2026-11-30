// The lines as the GPU reads them, in two float tables. A curve takes 16
// floats: its four points; its half width and the time the pen wrote it, at
// each end; how far along its stroke it starts, its length and its stroke.
// A stroke takes 8 floats: its color in bytes; its depth, its number and its
// length. The tables grow by doubling, and each keeps the first place that
// changed since the painter last sent it.

let curveFloats = 16
let strokeFloats = 8

/** A row of a table on the GPU holds 1024 texels: 256 curves or 512
 * strokes. A table grows by whole rows. */
let rowFloats = 4096

type t = {
  mutable curves: Float32Array.t,
  mutable count: int,
  mutable strokes: Float32Array.t,
  mutable strokeCount: int,
  /** The first curve and the first stroke that changed since they were
   * sent. */
  mutable changed: int,
  mutable strokeChanged: int,
}

/** Whole rows for `floats` floats. */
let rowsFor = floats => Math.Int.max(1, (floats + rowFloats - 1) / rowFloats) * rowFloats

let make = (~curves=1024, ~strokes=512) => {
  curves: Float32Array.fromLength(rowsFor(curves * curveFloats)),
  count: 0,
  strokes: Float32Array.fromLength(rowsFor(strokes * strokeFloats)),
  strokeCount: 0,
  changed: 0,
  strokeChanged: 0,
}

let clears = (lines: t) => {
  lines.count = 0
  lines.strokeCount = 0
  lines.changed = 0
  lines.strokeChanged = 0
}

/** Drops the curves from `count` on. */
let truncates = (lines: t, count) => {
  lines.count = Math.Int.min(lines.count, count)
  lines.changed = Math.Int.min(lines.changed, lines.count)
}

let copies: ('a, 'a) => unit = %raw(`(to, from) => to.set(from)`)

/** A table with room for `need` floats, in whole rows, by doubling. */
let roomy = (table: Float32Array.t, need) =>
  if need <= TypedArray.length(table) {
    table
  } else {
    let size = ref(Math.Int.max(rowFloats, TypedArray.length(table)))
    while size.contents < need {
      size := size.contents * 2
    }
    let next = Float32Array.fromLength(size.contents)
    copies(next, table)
    next
  }

/** Adds a stroke's curves for its stroke `stroke`. The first starts `from`
 * pad units along the stroke; `halfAt` and `bornAt` give the half width and
 * the time at a distance along it. Returns the distance at the end. */
let adds = (
  lines: t,
  curves: array<Ink.cubic>,
  ~stroke: int,
  ~from=0.,
  ~halfAt: float => float,
  ~bornAt: float => float,
) => {
  lines.curves = roomy(lines.curves, (lines.count + curves->Array.length) * curveFloats)
  lines.changed = Math.Int.min(lines.changed, lines.count)
  curves->Array.reduce(from, (along, c) => {
    let length = Curve.length(c)
    let f = lines.curves
    let at = lines.count * curveFloats
    [
      c.p0.x,
      c.p0.y,
      c.c1.x,
      c.c1.y,
      c.c2.x,
      c.c2.y,
      c.p3.x,
      c.p3.y,
      halfAt(along),
      halfAt(along +. length),
      bornAt(along),
      bornAt(along +. length),
      along,
      length,
      Int.toFloat(stroke),
      0.,
    ]->Array.forEachWithIndex((value, k) => TypedArray.set(f, at + k, value))
    lines.count = lines.count + 1
    along +. length
  })
}

/** Sets a stroke's color, depth, number and length. */
let sets = (lines: t, stroke: int, ~color: Ribbon.color, ~depth, ~seed, ~total) => {
  lines.strokes = roomy(lines.strokes, (stroke + 1) * strokeFloats)
  lines.strokeCount = Math.Int.max(lines.strokeCount, stroke + 1)
  lines.strokeChanged = Math.Int.min(lines.strokeChanged, stroke)
  let at = stroke * strokeFloats
  [
    Int.toFloat(color.r),
    Int.toFloat(color.g),
    Int.toFloat(color.b),
    Int.toFloat(color.a),
    depth,
    seed,
    total,
    0.,
  ]->Array.forEachWithIndex((value, k) => TypedArray.set(lines.strokes, at + k, value))
}

let float = (table, at) => TypedArray.get(table, at)->Option.getOr(0.)

/** A value of a curve: `k` from 0 to 15. */
let valueOf = (lines: t, curve, k) => float(lines.curves, curve * curveFloats + k)

let cubicOf = (lines: t, curve): Ink.cubic => {
  let point = k => Curve.point(valueOf(lines, curve, k), valueOf(lines, curve, k + 1))
  {p0: point(0), c1: point(2), c2: point(4), p3: point(6), from: 0, to: 0}
}

let cubicsIn = (lines: t, (first, count)) =>
  Array.fromInitializer(~length=count, k => cubicOf(lines, first + k))

/** The half width, the time, and the distance along the stroke, at `t` on
 * a curve. */
let halfAt = (lines: t, curve, t) => {
  let a = valueOf(lines, curve, 8)
  a +. (valueOf(lines, curve, 9) -. a) *. t
}

let bornAt = (lines: t, curve, t) => {
  let a = valueOf(lines, curve, 10)
  a +. (valueOf(lines, curve, 11) -. a) *. t
}

let alongAt = (lines: t, curve, t) =>
  valueOf(lines, curve, 12) +. Curve.alongAt(cubicOf(lines, curve), t)

let strokeOf = (lines: t, curve) => valueOf(lines, curve, 14)->Float.toInt

let colorOf = (lines: t, stroke): Ribbon.color => {
  let byte = k => float(lines.strokes, stroke * strokeFloats + k)->Float.toInt
  {r: byte(0), g: byte(1), b: byte(2), a: byte(3)}
}

let seedOf = (lines: t, stroke) => float(lines.strokes, stroke * strokeFloats + 5)

let totalOf = (lines: t, stroke) => float(lines.strokes, stroke * strokeFloats + 6)

/** The curve of a range whose center line passes nearest the point, and its
 * `t` there, if its ribbon covers the point. */
let covering = (lines: t, (first, count), point: Gesture.spot) => {
  let found = ref(None)
  for curve in first to first + count - 1 {
    let widest = Math.max(valueOf(lines, curve, 8), valueOf(lines, curve, 9))
    let box = Ink.lineBox(Bezier([cubicOf(lines, curve)]))
    let outside =
      point.x < box.left -. widest ||
      point.x > box.right +. widest ||
      point.y < box.top -. widest ||
      point.y > box.bottom +. widest
    if !outside {
      let (t, distance) = Curve.nearest(cubicOf(lines, curve), point)
      switch found.contents {
      | Some((_, _, best)) if best <= distance => ()
      | _ =>
        if distance <= halfAt(lines, curve, t) {
          found := Some((curve, t, distance))
        }
      }
    }
  }
  found.contents->Option.map(((curve, t, _)) => (curve, t))
}
