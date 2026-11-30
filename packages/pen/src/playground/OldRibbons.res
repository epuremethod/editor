// Ribbons as committed at 9f0c557, before the culling and the curves
// on the GPU: the dev page's old painter draws with it, to compare.

// The ink as the GPU draws it. The finished lines lie in one mesh, each
// stroke in a range of indices, so a frame draws them in one call; the paint
// areas lie in a mesh of their own, drawn before the lines. The live stroke
// has a small mesh: its frozen curves are added once each, and its tail is
// built again at each pen move.

type t = {
  lines: OldRibbon.mesh,
  areas: OldRibbon.mesh,
  /** The strokes the meshes hold, in order. */
  mutable known: array<Pad.stroke>,
  /** Each stroke's range of indices in `lines`: none for a paint area. */
  mutable ranges: array<(int, int)>,
  /** Each paint area's ranges in `areas`, with its stroke's id. */
  mutable shapes: array<(string, OldArea.t)>,
  mutable places: Dict.t<int>,
  /** Each stroke's length along its line, in pad units: none for an area. */
  mutable totals: array<float>,
  /** The strokes the pen wrote while the meshes lived: only their points
   * keep the time they were written, on the clock of this page. */
  fresh: Set.t<string>,
  /** How many times the meshes were built again from all the strokes. */
  mutable builds: int,
  /** The normal pressure the lines drawn with the pressure were built at. */
  mutable normal: float,
}

let make = () => {
  lines: OldRibbon.make(),
  areas: OldRibbon.make(~vertices=1024, ~indices=3072),
  known: [],
  ranges: [],
  shapes: [],
  places: Dict.make(),
  totals: [],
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
let halfOf = (stroke: Pad.stroke, look: OldRibbon.look, ~normal) =>
  stroke.pressure == Some(true)
    ? {
        let pressure = alongOf(stroke.raw, Ink.felt(stroke.raw), ~none=normal)
        Some(along => Ink.pressed(look.half, pressure(along), ~normal))
      }
    : None

let drewWithPressure = (stroke: Pad.stroke) => stroke.pressure == Some(true) && stroke.area == None

/** The newest stroke is nearest: depths fall from 1 by a millionth. */
let depthOf = index => 1. -. Int.toFloat(index + 1) *. 1e-6

/** A stroke's look, at its depth. */
type looks = (Pad.stroke, ~depth: float) => OldRibbon.look

let spots = (points: array<Ink.point>) => points->Array.map((p): Gesture.spot => {x: p.x, y: p.y})

let adds = (ribbons: t, stroke: Pad.stroke, index, ~settings: Ink.settings, ~looks: looks) => {
  let look = looks(stroke, ~depth=depthOf(index))
  let start = ribbons.lines.count
  let total = switch stroke.area {
  | Some(cuts) => {
      ribbons.shapes->Array.push((stroke.id, OldArea.adds(ribbons.areas, spots(stroke.raw), cuts, look)))
      0.
    }
  | None => {
      let born = ribbons.fresh->Set.has(stroke.id) ? bornOf(stroke.raw) : _ => never
      OldRibbon.adds(
        ribbons.lines,
        OldRibbon.pointsOf(Pad.lineOf(stroke, settings)),
        look,
        ~born,
        ~halfAt=?halfOf(stroke, look, ~normal=settings.normal),
        ~seed=Int.toFloat(index),
      )
    }
  }
  ribbons.totals->Array.push(total)
  ribbons.ranges->Array.push((start, ribbons.lines.count - start))
  ribbons.places->Dict.set(stroke.id, index)
}

/** Builds the meshes again from all the strokes. */
let builds = (ribbons: t, strokes, ~settings: Ink.settings, ~looks) => {
  OldRibbon.clears(ribbons.lines)
  OldRibbon.clears(ribbons.areas)
  ribbons.ranges = []
  ribbons.shapes = []
  ribbons.places = Dict.make()
  ribbons.totals = []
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

/** The ranges of lines a frame draws: those that stay, then those that
 * move. Neighbours that stay are drawn as one range. */
let parts = (ribbons: t, ~moving: array<string>) => {
  let moves =
    moving
    ->Array.filterMap(id => ribbons.places->Dict.get(id))
    ->Array.toSorted((a, b) => Int.toFloat(a - b))
    ->Array.filterMap(index => ribbons.ranges[index])
    ->Array.filter(((_, count)) => count > 0)
  let still = []
  let from = moves->Array.reduce(0, (from, (start, count)) => {
    if start > from {
      still->Array.push((from, start - from))
    }
    start + count
  })
  if ribbons.lines.count > from {
    still->Array.push((from, ribbons.lines.count - from))
  }
  (still, moves)
}

/** The strokes whose lines lie in a range of indices. */
let idsIn = (ribbons: t, (start, count)) =>
  ribbons.known
  ->Array.filterWithIndex((_, index) =>
    switch ribbons.ranges[index] {
    | Some((from, many)) => many > 0 && from >= start && from + many <= start + count
    | None => false
    }
  )
  ->Array.map(stroke => stroke.id)

/** The lines or the paint areas hold the point. */
let covers = (ribbons: t, point) =>
  OldRibbon.covers(ribbons.lines, point) ||
  ribbons.shapes->Array.some(((_, area)) => OldArea.covers(ribbons.areas, area, point))

/** The stroke under the pen. */
type live = {
  mesh: OldRibbon.mesh,
  mutable id: string,
  /** The frozen curves the mesh holds, and the counts after them. */
  mutable frozen: int,
  mutable mark: (int, int),
  mutable area: option<OldArea.t>,
  /** The distance along the stroke where its frozen curves end, and where
   * its tail ends. */
  mutable frozenAlong: float,
  mutable total: float,
}

let live = () => {
  mesh: OldRibbon.make(~vertices=1024, ~indices=3072),
  id: "",
  frozen: 0,
  mark: (0, 0),
  area: None,
  frozenAlong: 0.,
  total: 0.,
}

let clearsLive = (live: live) => {
  OldRibbon.clears(live.mesh)
  live.id = ""
  live.frozen = 0
  live.mark = (0, 0)
  live.area = None
  live.frozenAlong = 0.
  live.total = 0.
}

/** Follows the live stroke: the curves frozen since the last move are
 * added, and the tail of pen points from `tail` on is built again. `seed` is
 * its number, after the finished strokes. */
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
          OldRibbon.clears(live.mesh)
          live.area = Some(OldArea.adds(live.mesh, spots(stroke.raw), cuts, look))
        }
      | None => {
          let (vertices, count) = live.mark
          OldRibbon.truncates(live.mesh, ~vertices, ~count)
          let curves = switch stroke.line {
          | Some(Bezier(curves)) => curves
          | _ => []
          }
          let born = bornOf(stroke.raw)
          let halfAt = halfOf(stroke, look, ~normal)
          let seed = Int.toFloat(seed)
          if curves->Array.length > live.frozen {
            let fresh = curves->Array.slice(~start=live.frozen)
            live.frozenAlong = OldRibbon.adds(
              live.mesh,
              OldRibbon.pointsOf(Bezier(fresh)),
              look,
              ~from=live.frozenAlong,
              ~born,
              ~halfAt?,
              ~seed,
            )
            live.frozen = curves->Array.length
            live.mark = (live.mesh.vertices, live.mesh.count)
          }
          let joined = switch curves->Array.at(-1) {
          | Some(last) => [({x: last.p3.x, y: last.p3.y}: Gesture.spot)]
          | None => []
          }
          let rest = spots(stroke.raw->Array.slice(~start=curves == [] ? 0 : tail))
          live.total = rest != []
            ? OldRibbon.adds(live.mesh, [...joined, ...rest], look, ~from=live.frozenAlong, ~born, ~halfAt?, ~seed)
            : live.frozenAlong
        }
      }
    }
  }

/** The live stroke holds the point. */
let liveCovers = (live: live, point) =>
  switch live.area {
  | Some(area) => OldArea.covers(live.mesh, area, point)
  | None => OldRibbon.covers(live.mesh, point)
  }
