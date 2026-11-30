// The ink as the GPU draws it. The finished lines lie in one table of
// curves, each stroke in a range of curves, in the order of the strokes; the
// vertex shader cuts each curve into pieces. The paint areas lie in a mesh
// of triangles, drawn before the lines. An R-tree holds the box of each
// stroke and of each paint area, so a frame draws only the ink that meets
// the view, and a hit test measures only the curves near the point. The live
// stroke has a table of its own: its frozen curves are written once each,
// and its tail is written again at each pen move.

/** What the R-tree finds: a stroke of lines by its number, or a paint area
 * by its place in `shapes`. */
type item = Line(int) | Paint(int)

type t = {
  lines: Lines.t,
  areas: Ribbon.mesh,
  /** The strokes the tables hold, in order. */
  mutable known: array<Pad.stroke>,
  /** Each stroke's range of curves in `lines`: none for a paint area. */
  mutable ranges: array<(int, int)>,
  /** Each paint area's ranges in `areas`, with its stroke's id. */
  mutable shapes: array<(string, Area.t)>,
  mutable places: Dict.t<int>,
  /** The box of each stroke, with its width, and of each paint area. */
  mutable boxes: Rtree.t<item>,
  /** How many times the tables changed. */
  mutable changes: int,
  /** The strokes the pen wrote while the tables lived: only their points
   * keep the time they were written, on the clock of this page. */
  fresh: Set.t<string>,
  /** How many times the tables were built again from all the strokes. */
  mutable builds: int,
  /** The normal pressure the lines drawn with the pressure were built at. */
  mutable normal: float,
}

let make = () => {
  lines: Lines.make(),
  areas: Ribbon.make(~vertices=1024, ~indices=3072),
  known: [],
  ranges: [],
  shapes: [],
  places: Dict.make(),
  boxes: Rtree.make(),
  changes: 0,
  fresh: Set.make(),
  builds: 0,
  normal: Ink.defaults.normal,
}

/** A time long before any stroke of this page. */
let never = -1e6

/** A value of the raw points, one for each, at a distance along them,
 * between the two points around it. */
let alongOf = (raw: array<Ink.point>, values: array<float>, ~none: float) => {
  let alongs = []
  raw->Array.forEachWithIndex((point, index) => {
    let along = switch raw[index - 1] {
    | Some(before) if index > 0 =>
      alongs->Array.at(-1)->Option.getOr(0.) +. Math.hypot(point.x -. before.x, point.y -. before.y)
    | _ => 0.
    }
    alongs->Array.push(along)
  })
  let n = alongs->Array.length
  along =>
    if n == 0 {
      none
    } else {
      // The last point at or before the distance, by a binary search.
      let low = ref(0)
      let high = ref(n - 1)
      while low.contents < high.contents {
        let middle = (low.contents + high.contents + 1) / 2
        if alongs->Array.getUnsafe(middle) <= along {
          low := middle
        } else {
          high := middle - 1
        }
      }
      let i = low.contents
      switch (alongs[i + 1], values[i + 1]) {
      | (Some(next), Some(later)) if next > alongs->Array.getUnsafe(i) => {
          let k = (along -. alongs->Array.getUnsafe(i)) /. (next -. alongs->Array.getUnsafe(i))
          let earlier = values->Array.getUnsafe(i)
          earlier +. (later -. earlier) *. Math.max(0., Math.min(1., k))
        }
      | _ => values->Array.getUnsafe(i)
      }
    }
}

/** The time the pen wrote the point at a distance along the raw points, in
 * seconds, from the pointer's time stamps. */
let bornOf = (raw: array<Ink.point>) =>
  alongOf(raw, raw->Array.map(point => point.t->Option.mapOr(never, t => t /. 1000.)), ~none=never)

/** The half width at a distance along the stroke, when the pen drew it with
 * the pressure. */
let pressedOf = (stroke: Pad.stroke, ~half, ~normal) =>
  stroke.pressure == Some(true)
    ? {
        let pressure = alongOf(stroke.raw, Ink.felt(stroke.raw), ~none=normal)
        Some(along => Ink.pressed(half, pressure(along), ~normal))
      }
    : None

let halfOf = (stroke: Pad.stroke, look: Ribbon.look, ~normal) => pressedOf(stroke, ~half=look.half, ~normal)

let drewWithPressure = (stroke: Pad.stroke) => stroke.pressure == Some(true) && stroke.area == None

/** The newest stroke is nearest: depths fall from 1 by a millionth. */
let depthOf = index => 1. -. Int.toFloat(index + 1) *. 1e-6

/** A stroke's look, at its depth. */
type looks = (Pad.stroke, ~depth: float) => Ribbon.look

let spots = (points: array<Ink.point>) => points->Array.map((p): Gesture.spot => {x: p.x, y: p.y})

let grown = (box: Ink.bounds, by): Ink.bounds => {
  left: box.left -. by,
  top: box.top -. by,
  right: box.right +. by,
  bottom: box.bottom +. by,
}

/** The widest half width of curves: a half width goes straight from one end
 * of a curve to the other, so the widest lies at an end. */
let widestOf = (curves: array<Ink.cubic>, ~halfAt: float => float) => {
  let (widest, _) = curves->Array.reduce((0., 0.), ((widest, along), c) => {
    let next = along +. Curve.length(c)
    (Math.max(widest, Math.max(halfAt(along), halfAt(next))), next)
  })
  widest
}

/** A stroke of lines as the GPU draws it: its curves, and the box of its ink
 * with its widest half width. */
let inkBoxOf = (stroke: Pad.stroke, line: Ink.line, ~settings: Ink.settings) => {
  let half = Pad.widthOf(stroke, settings) /. 2.
  let curves = Curve.ofLine(line)
  let halfAt = pressedOf(stroke, ~half, ~normal=settings.normal)->Option.getOr(_ => half)
  (curves, grown(Ink.lineBox(Bezier(curves)), widestOf(curves, ~halfAt)))
}

/** The widest half width of a range of curves: a half width goes straight
 * from one end of a curve to the other. */
let widestIn = (lines: Lines.t, (first, count)) => {
  let most = ref(0.)
  for curve in first to first + count - 1 {
    most := Math.max(most.contents, Math.max(Lines.valueOf(lines, curve, 8), Lines.valueOf(lines, curve, 9)))
  }
  most.contents
}

let adds = (ribbons: t, stroke: Pad.stroke, index, ~settings: Ink.settings, ~looks: looks) => {
  let look = looks(stroke, ~depth=depthOf(index))
  let lines = ribbons.lines
  let first = lines.count
  let total = switch stroke.area {
  | Some(cuts) => {
      let place = ribbons.shapes->Array.length
      ribbons.shapes->Array.push((stroke.id, Area.adds(ribbons.areas, spots(stroke.raw), cuts, look)))
      Rtree.insert(ribbons.boxes, stroke.raw->Array.reduce(Ink.empty, Ink.spread), Paint(place))
      0.
    }
  | None => {
      let (curves, box) = inkBoxOf(stroke, Pad.lineOf(stroke, settings), ~settings)
      Rtree.insert(ribbons.boxes, box, Line(index))
      let total = Lines.adds(
        lines,
        curves,
        ~stroke=index,
        ~halfAt=halfOf(stroke, look, ~normal=settings.normal)->Option.getOr(_ => look.half),
        ~bornAt=ribbons.fresh->Set.has(stroke.id) ? bornOf(stroke.raw) : _ => never,
      )
      total
    }
  }
  Lines.sets(lines, index, ~color=look.color, ~depth=look.depth, ~seed=Int.toFloat(index), ~total)
  ribbons.ranges->Array.push((first, lines.count - first))
  ribbons.places->Dict.set(stroke.id, index)
  ribbons.changes = ribbons.changes + 1
}

/** Builds the tables again from all the strokes. */
let builds = (ribbons: t, strokes, ~settings: Ink.settings, ~looks) => {
  Lines.clears(ribbons.lines)
  Ribbon.clears(ribbons.areas)
  ribbons.ranges = []
  ribbons.shapes = []
  ribbons.places = Dict.make()
  ribbons.boxes = Rtree.make()
  ribbons.changes = ribbons.changes + 1
  strokes->Array.forEachWithIndex((stroke, index) => adds(ribbons, stroke, index, ~settings, ~looks))
  ribbons.known = strokes
  ribbons.normal = settings.normal
  ribbons.builds = ribbons.builds + 1
}

type change = Same | Appended | Built

/** Follows the strokes: one new stroke on top is added, and any other
 * change builds the meshes again. A new normal pressure builds them again
 * when a line was drawn with the pressure. */
let syncs = (ribbons: t, strokes: array<Pad.stroke>, ~settings: Ink.settings, ~looks) => {
  let known = ribbons.known
  if settings.normal != ribbons.normal && known->Array.some(drewWithPressure) {
    builds(ribbons, strokes, ~settings, ~looks)
    Built
  } else if strokes === known {
    Same
  } else if (
    strokes->Array.length == known->Array.length + 1 &&
      known->Array.everyWithIndex((stroke, index) => strokes->Array.getUnsafe(index) === stroke)
  ) {
    let index = known->Array.length
    adds(ribbons, strokes->Array.getUnsafe(index), index, ~settings, ~looks)
    ribbons.known = strokes
    ribbons.normal = settings.normal
    Appended
  } else {
    builds(ribbons, strokes, ~settings, ~looks)
    Built
  }
}

/** Two ranges that stay are drawn as one when fewer curves than this lie
 * between them: the GPU clips a few curves out of view faster than it takes
 * one more call. */
let gap = 64

/** The ranges of curves a frame draws: those that stay and meet the view,
 * then those that move, whole. Ranges that stay join when they touch or
 * when a short gap lies between them, but never across a range that moves. */
let parts = (ribbons: t, ~view: Ink.bounds, ~moving: array<string>) => {
  let moved = moving->Array.filterMap(id => ribbons.places->Dict.get(id))
  let away = Set.fromArray(moved)
  let moves =
    moved
    ->Array.toSorted((a, b) => Int.toFloat(a - b))
    ->Array.filterMap(index => ribbons.ranges[index])
    ->Array.filter(((_, count)) => count > 0)
  let seen =
    Rtree.search(ribbons.boxes, view)
    ->Array.filterMap(item =>
      switch item {
      | Line(index) if !(away->Set.has(index)) => ribbons.ranges[index]
      | Line(_) | Paint(_) => None
      }
    )
    ->Array.filter(((_, count)) => count > 0)
    ->Array.toSorted(((a, _), (b, _)) => Int.toFloat(a - b))
  let still = []
  seen->Array.forEach(((start, count)) => {
    let last = still->Array.length - 1
    switch still[last] {
    | Some((from, many)) =>
      let end = from + many
      let crosses = moves->Array.some(((move, _)) => move >= end && move < start)
      if start - end < gap && !crosses {
        still->Array.setUnsafe(last, (from, start + count - from))
      } else {
        still->Array.push((start, count))
      }
    | None => still->Array.push((start, count))
    }
  })
  (still, moves)
}

/** The paint areas a frame draws, in order: those that meet the view, and
 * those that move. */
let areasIn = (ribbons: t, ~view: Ink.bounds, ~moving: array<string>=[]) => {
  let seen = Set.make()
  Rtree.search(ribbons.boxes, view)->Array.forEach(item =>
    switch item {
    | Paint(place) => seen->Set.add(place)
    | Line(_) => ()
    }
  )
  let away = Set.fromArray(moving)
  ribbons.shapes->Array.filterWithIndex(((id, _), place) => seen->Set.has(place) || away->Set.has(id))
}

/** A stroke's color. */
let colorOf = (ribbons: t, index) => Lines.colorOf(ribbons.lines, index)

/** A stroke's curves, as the GPU draws them. */
let curvesOf = (ribbons: t, id) =>
  ribbons.places
  ->Dict.get(id)
  ->Option.flatMap(index => ribbons.ranges[index])
  ->Option.mapOr([], range => Lines.cubicsIn(ribbons.lines, range))

/** Where the ink at a place lies on its stroke. */
type ink = {along: float, born: float, number: float}

let inkOf = (lines: Lines.t, (curve, t)): ink => {
  along: Lines.alongAt(lines, curve, t),
  born: Lines.bornAt(lines, curve, t),
  number: Lines.seedOf(lines, Lines.strokeOf(lines, curve)),
}

/** The strokes of lines whose boxes hold the point, the newest first. */
let linesAt = (ribbons: t, point: Gesture.spot) =>
  Rtree.search(ribbons.boxes, {left: point.x, top: point.y, right: point.x, bottom: point.y})
  ->Array.filterMap(item =>
    switch item {
    | Line(index) => ribbons.ranges[index]
    | Paint(_) => None
    }
  )
  ->Array.toSorted(((a, _), (b, _)) => Int.toFloat(b - a))

/** The ink of the newest stroke of lines that covers the point, where its
 * center line passes nearest. */
let inkAt = (ribbons: t, point: Gesture.spot) =>
  linesAt(ribbons, point)->Array.reduce(None, (found, range) =>
    switch found {
    | Some(_) => found
    | None => Lines.covering(ribbons.lines, range, point)->Option.map(place => inkOf(ribbons.lines, place))
    }
  )

/** The lines or the paint areas hold the point. */
let covers = (ribbons: t, point: Gesture.spot) =>
  linesAt(ribbons, point)->Array.some(range => Lines.covering(ribbons.lines, range, point) != None) ||
    Rtree.search(ribbons.boxes, {left: point.x, top: point.y, right: point.x, bottom: point.y})->Array.some(item =>
      switch item {
      | Paint(place) =>
        ribbons.shapes[place]->Option.mapOr(false, ((_, area)) => Area.covers(ribbons.areas, area, point))
      | Line(_) => false
      }
    )

/** The strokes whose lines lie in a range of curves. */
let idsIn = (ribbons: t, (start, count)) =>
  ribbons.known
  ->Array.filterWithIndex((_, index) =>
    switch ribbons.ranges[index] {
    | Some((from, many)) => many > 0 && from >= start && from + many <= start + count
    | None => false
    }
  )
  ->Array.map(stroke => stroke.id)

/** The stroke under the pen. Its lines have a table of their own, with the
 * stroke in its first row; a paint area has a mesh. */
type live = {
  lines: Lines.t,
  mesh: Ribbon.mesh,
  mutable id: string,
  /** The frozen curves of the stroke's line that the table holds, and the
   * curves they take there: the tail comes after them. */
  mutable fitted: int,
  mutable frozen: int,
  /** The first curve the last move wrote. */
  mutable written: int,
  mutable area: option<Area.t>,
  /** The distance along the stroke where its frozen curves end, and where
   * its tail ends. */
  mutable frozenAlong: float,
  mutable total: float,
}

let live = () => {
  lines: Lines.make(~curves=256, ~strokes=1),
  mesh: Ribbon.make(~vertices=1024, ~indices=3072),
  id: "",
  fitted: 0,
  frozen: 0,
  written: 0,
  area: None,
  frozenAlong: 0.,
  total: 0.,
}

let clearsLive = (live: live) => {
  Lines.clears(live.lines)
  Ribbon.clears(live.mesh)
  live.id = ""
  live.fitted = 0
  live.frozen = 0
  live.written = 0
  live.area = None
  live.frozenAlong = 0.
  live.total = 0.
}

/** Follows the live stroke: the curves frozen since the last move are
 * written, and the tail of pen points from `tail` on is written again.
 * `seed` is its number, after the finished strokes. */
let lives = (live: live, stroke: option<Pad.stroke>, ~tail: int, ~looks: looks, ~normal, ~seed=0) =>
  switch stroke {
  | None => clearsLive(live)
  | Some(stroke) => {
      if stroke.id != live.id {
        clearsLive(live)
        live.id = stroke.id
      }
      let look = looks(stroke, ~depth=0.)
      switch stroke.area {
      | Some(cuts) => {
          Ribbon.clears(live.mesh)
          live.area = Some(Area.adds(live.mesh, spots(stroke.raw), cuts, look))
        }
      | None => {
          let lines = live.lines
          let curves = switch stroke.line {
          | Some(Bezier(curves)) => curves
          | _ => []
          }
          let bornAt = bornOf(stroke.raw)
          let halfAt = halfOf(stroke, look, ~normal)->Option.getOr(_ => look.half)
          live.written = live.frozen
          Lines.truncates(lines, live.frozen)
          if curves->Array.length > live.fitted {
            let fresh = curves->Array.slice(~start=live.fitted)->Array.flatMap(c => Curve.splits(c))
            live.frozenAlong = Lines.adds(lines, fresh, ~stroke=0, ~from=live.frozenAlong, ~halfAt, ~bornAt)
            live.fitted = curves->Array.length
            live.frozen = lines.count
          }
          let joined = switch curves->Array.at(-1) {
          | Some(last) => [last.p3]
          | None => []
          }
          let rest = stroke.raw->Array.slice(~start=curves == [] ? 0 : tail)
          live.total = rest != []
            ? Lines.adds(lines, Curve.through([...joined, ...rest]), ~stroke=0, ~from=live.frozenAlong, ~halfAt, ~bornAt)
            : live.frozenAlong
          Lines.sets(lines, 0, ~color=look.color, ~depth=0., ~seed=Int.toFloat(seed), ~total=live.total)
        }
      }
    }
  }

/** The curves the live stroke wrote: the frozen ones, then its tail. */
let liveCurves = (live: live) => Lines.cubicsIn(live.lines, (0, live.lines.count))

/** The live stroke holds the point. */
let liveCovers = (live: live, point) =>
  switch live.area {
  | Some(area) => Area.covers(live.mesh, area, point)
  | None => Lines.covering(live.lines, (0, live.lines.count), point) != None
  }
