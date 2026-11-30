// Area as committed at 9f0c557, before the culling and the curves
// on the GPU: the dev page's old painter draws with it, to compare.

// A paint area for the GPU: a fan from the first point of its outline, a
// ribbon for each cut, and a quad over its box. The stencil keeps the pixels
// that an odd number of fan triangles hold, less the cuts, and the quad lays
// the area's color on them. An outline may cross itself: the odd count still
// gives its inside.

type t = {
  /** The ranges of indices of the fan, of the cuts and of the quad. */
  fan: (int, int),
  cuts: (int, int),
  quad: (int, int),
}

let adds = (mesh: OldRibbon.mesh, outline: array<Gesture.spot>, cuts: array<Ink.cut>, look: OldRibbon.look) => {
  let point = (spot: Gesture.spot) =>
    OldRibbon.vertex(mesh, look, ~x=spot.x, ~y=spot.y, ~dx=0., ~dy=0., ~side=0.)
  let n = outline->Array.length
  let start = mesh.count
  if n >= 3 {
    OldRibbon.grows(mesh, ~vertices=n, ~indices=3 * n)
    let first = mesh.vertices
    outline->Array.forEach(spot => ignore(point(spot)))
    for index in 1 to n - 2 {
      OldRibbon.triangle(mesh, first, first + index, first + index + 1)
    }
  }
  let fan = (start, mesh.count - start)
  let start = mesh.count
  cuts->Array.forEach(cut =>
    ignore(OldRibbon.adds(mesh, [{x: cut.a.x, y: cut.a.y}, {x: cut.b.x, y: cut.b.y}], {...look, half: cut.width /. 2.}))
  )
  let cutRange = (start, mesh.count - start)
  let start = mesh.count
  if n >= 3 {
    let box = outline->Array.reduce(Ink.empty, (box, spot) =>
      Ink.spread(box, {x: spot.x, y: spot.y, p: 1.})
    )
    OldRibbon.grows(mesh, ~vertices=4, ~indices=6)
    let a = point({x: box.left, y: box.top})
    let b = point({x: box.right, y: box.top})
    let c = point({x: box.right, y: box.bottom})
    let d = point({x: box.left, y: box.bottom})
    OldRibbon.triangle(mesh, a, b, c)
    OldRibbon.triangle(mesh, a, c, d)
  }
  {fan, cuts: cutRange, quad: (start, mesh.count - start)}
}

/** The area holds the point: an odd number of its fan triangles hold it, and
 * no cut covers it. */
let covers = (mesh: OldRibbon.mesh, area: t, point: Gesture.spot) => {
  let (start, count) = area.fan
  let (cutStart, cutCount) = area.cuts
  // A point on an edge that two fan triangles share would count twice. The
  // GPU counts a pixel once, so the count reads a point just off the edges.
  let off: Gesture.spot = {x: point.x +. 1.3e-7, y: point.y +. 0.7e-7}
  mod(OldRibbon.holding(mesh, ~start, ~count, off), 2) == 1 &&
    !OldRibbon.covers(mesh, ~start=cutStart, ~count=cutCount, point)
}
