// Ribbon as committed at 9f0c557, before the culling and the curves
// on the GPU: the dev page's old painter draws with it, to compare.

// A stroke as a ribbon of triangles for the GPU. The ribbon follows the
// flattened line: two vertices at each point, one on each side, a half disc
// at each end, and a fan on the outer side of a sharp turn. A vertex keeps
// its center and a direction; the vertex shader puts it at the center plus
// the direction times the half width, so the ribbon is the same at every
// zoom.

/** A vertex is 13 floats, 52 bytes: its center (2), its direction (2), its
 * side (1), its half width (1) and its depth (1), then its color as 4 bytes
 * in the next float's place. For the shader effects, it then keeps where it
 * lies on its stroke: the distance from the stroke's start (1), the time the
 * pen wrote it, in seconds (1), the stroke's number (1) and the stroke's
 * normal there (2). */
let stride = 52
let floats = 13

/** Where the next vertices lie on their stroke. */
type place = {
  mutable along: float,
  mutable born: float,
  mutable seed: float,
  mutable nx: float,
  mutable ny: float,
}

type mesh = {
  mutable data: ArrayBuffer.t,
  mutable f: Float32Array.t,
  mutable b: Uint8Array.t,
  mutable vertices: int,
  mutable indices: Uint32Array.t,
  mutable count: int,
  place: place,
}

let copies: ('a, 'a) => unit = %raw(`(to, from) => to.set(from)`)

let make = (~vertices=4096, ~indices=12288) => {
  let data = ArrayBuffer.make(vertices * stride)
  {
    data,
    f: Float32Array.fromBuffer(data),
    b: Uint8Array.fromBuffer(data),
    vertices: 0,
    indices: Uint32Array.fromLength(indices),
    count: 0,
    place: {along: 0., born: 0., seed: 0., nx: 0., ny: 0.},
  }
}

let clears = (mesh: mesh) => {
  mesh.vertices = 0
  mesh.count = 0
}

/** Drops what came after these counts. */
let truncates = (mesh: mesh, ~vertices, ~count) => {
  mesh.vertices = vertices
  mesh.count = count
}

/** The vertices the mesh can hold. */
let room = (mesh: mesh) => ArrayBuffer.byteLength(mesh.data) / stride

/** Makes room for more vertices and indices, by doubling. */
let grows = (mesh: mesh, ~vertices, ~indices) => {
  let need = mesh.vertices + vertices
  if need > room(mesh) {
    let size = ref(room(mesh))
    while size.contents < need {
      size := size.contents * 2
    }
    let data = ArrayBuffer.make(size.contents * stride)
    let b = Uint8Array.fromBuffer(data)
    copies(b, mesh.b)
    mesh.data = data
    mesh.f = Float32Array.fromBuffer(data)
    mesh.b = b
  }
  let need = mesh.count + indices
  if need > TypedArray.length(mesh.indices) {
    let size = ref(TypedArray.length(mesh.indices))
    while size.contents < need {
      size := size.contents * 2
    }
    let next = Uint32Array.fromLength(size.contents)
    copies(next, mesh.indices)
    mesh.indices = next
  }
}

type color = Ribbon.color = {r: int, g: int, b: int, a: int}

/** "#rrggbb" and an opacity, as four bytes. */
let colorOf = (hex: string, opacity: float) => {
  r: Color.channel(hex, 1),
  g: Color.channel(hex, 3),
  b: Color.channel(hex, 5),
  a: Math.round(Math.max(0., Math.min(1., opacity)) *. 255.)->Float.toInt,
}

type look = Ribbon.look = {half: float, depth: float, color: color}

let vertex = (mesh: mesh, look: look, ~x, ~y, ~dx, ~dy, ~side) => {
  let index = mesh.vertices
  let at = index * floats
  let f = mesh.f
  TypedArray.set(f, at, x)
  TypedArray.set(f, at + 1, y)
  TypedArray.set(f, at + 2, dx)
  TypedArray.set(f, at + 3, dy)
  TypedArray.set(f, at + 4, side)
  TypedArray.set(f, at + 5, look.half)
  TypedArray.set(f, at + 6, look.depth)
  let byte = index * stride + 28
  TypedArray.set(mesh.b, byte, look.color.r)
  TypedArray.set(mesh.b, byte + 1, look.color.g)
  TypedArray.set(mesh.b, byte + 2, look.color.b)
  TypedArray.set(mesh.b, byte + 3, look.color.a)
  let place = mesh.place
  TypedArray.set(f, at + 8, place.along)
  TypedArray.set(f, at + 9, place.born)
  TypedArray.set(f, at + 10, place.seed)
  TypedArray.set(f, at + 11, place.nx)
  TypedArray.set(f, at + 12, place.ny)
  mesh.vertices = index + 1
  index
}

let triangle = (mesh: mesh, a, b, c) => {
  let at = mesh.count
  TypedArray.set(mesh.indices, at, a)
  TypedArray.set(mesh.indices, at + 1, b)
  TypedArray.set(mesh.indices, at + 2, c)
  mesh.count = at + 3
}

/** The chord stays within this many pad units of the curve, and a side of a
 * fan within this many pad units of its circle: under 0.25 px on the screen
 * up to zoom 12.5, past the largest zoom of 8. */
let tolerance = 0.02

/** A step of a fan turns by at most 15 degrees, and a whole turn takes at
 * most 720 steps. */
let widestStep = Math.Constants.pi /. 12.
let narrowestStep = Math.Constants.pi /. 360.

/** The turn of each side of a fan of this radius, in pad units: a side
 * stays within `tolerance` of the circle. */
let stepOf = (radius: float) =>
  radius <= tolerance
    ? widestStep
    : Math.max(narrowestStep, Math.min(widestStep, 2. *. Math.acos(1. -. tolerance /. radius)))

/** A fan around a point: its rim turns by `turn` radians from the angle
 * `from`, in steps that keep the rim on its circle at its half width. */
let fan = (mesh: mesh, look: look, x, y, ~from, ~turn) => {
  let steps = Math.Int.max(1, Math.ceil(Math.abs(turn) /. stepOf(look.half))->Float.toInt)
  grows(mesh, ~vertices=steps + 2, ~indices=steps * 3)
  let center = vertex(mesh, look, ~x, ~y, ~dx=0., ~dy=0., ~side=0.)
  let rim = index => {
    let angle = from +. turn *. Int.toFloat(index) /. Int.toFloat(steps)
    vertex(mesh, look, ~x, ~y, ~dx=Math.cos(angle), ~dy=Math.sin(angle), ~side=1.)
  }
  let last = ref(rim(0))
  for index in 1 to steps {
    let next = rim(index)
    triangle(mesh, center, last.contents, next)
    last := next
  }
}

let pi = Math.Constants.pi

/** A sharp turn gets a fan; a gentle one a mitered pair. */
let sharp = Math.cos(pi /. 7.)

/** Adds the ribbon of a line, given as points in pad units. The line starts
 * `from` pad units along its stroke, `born` gives the time the pen wrote the
 * point at a distance along it, and `halfAt` its half width there, when it
 * is not the look's. Returns the distance at its end. */
let adds = (
  mesh: mesh,
  points: array<Gesture.spot>,
  look: look,
  ~from=0.,
  ~born: float => float=_ => 0.,
  ~halfAt: option<float => float>=?,
  ~seed=0.,
) => {
  let kept = []
  points->Array.forEach(point =>
    switch kept->Array.at(-1) {
    | Some(last: Gesture.spot) if Math.abs(last.x -. point.x) +. Math.abs(last.y -. point.y) < 1e-4 => ()
    | _ => kept->Array.push(point)
    }
  )
  let n = kept->Array.length
  let alongs = Array.make(~length=n, from)
  for index in 1 to n - 1 {
    let a = kept->Array.getUnsafe(index - 1)
    let b = kept->Array.getUnsafe(index)
    alongs->Array.setUnsafe(index, alongs->Array.getUnsafe(index - 1) +. Math.hypot(b.x -. a.x, b.y -. a.y))
  }
  let place = mesh.place
  place.seed = seed
  let shown = ref(look)
  // The vertices that follow lie at this point, where the stroke's normal is
  // the turn of the mean of its tangents.
  let at = index => {
    let along = alongs->Array.getUnsafe(index)
    let toward = (k: int) =>
      if k < 0 || k + 1 >= n {
        (0., 0.)
      } else {
        let a = kept->Array.getUnsafe(k)
        let b = kept->Array.getUnsafe(k + 1)
        let length = Math.max(1e-9, Math.hypot(b.x -. a.x, b.y -. a.y))
        ((b.x -. a.x) /. length, (b.y -. a.y) /. length)
      }
    let (ax, ay) = toward(index - 1)
    let (bx, by) = toward(index)
    let (tx, ty) = (ax +. bx, ay +. by)
    let length = Math.hypot(tx, ty)
    place.along = along
    place.born = born(along)
    shown := halfAt->Option.mapOr(look, halfAt => {...look, half: halfAt(along)})
    if length > 1e-9 {
      place.nx = -.ty /. length
      place.ny = tx /. length
    } else {
      place.nx = 0.
      place.ny = 0.
    }
  }
  switch n {
  | 0 => ()
  | 1 => {
      let one = kept->Array.getUnsafe(0)
      at(0)
      fan(mesh, shown.contents, one.x, one.y, ~from=0., ~turn=2. *. pi)
    }
  | _ => {
      let point = index => kept->Array.getUnsafe(index)
      let tangent = index => {
        let a = point(index)
        let b = point(index + 1)
        let dx = b.x -. a.x
        let dy = b.y -. a.y
        let length = Math.sqrt(dx *. dx +. dy *. dy)
        (dx /. length, dy /. length)
      }
      grows(mesh, ~vertices=2 * n + 2, ~indices=6 * n)
      let pair = (index, nx, ny) => {
        at(index)
        let p = point(index)
        let left = vertex(mesh, shown.contents, ~x=p.x, ~y=p.y, ~dx=nx, ~dy=ny, ~side=1.)
        let right = vertex(mesh, shown.contents, ~x=p.x, ~y=p.y, ~dx=-.nx, ~dy=-.ny, ~side=-1.)
        (left, right)
      }
      let joins = ((l0, r0), (l1, r1)) => {
        triangle(mesh, l0, r0, l1)
        triangle(mesh, r0, r1, l1)
      }
      let (tx, ty) = tangent(0)
      let first = point(0)
      at(0)
      fan(mesh, shown.contents, first.x, first.y, ~from=Math.atan2(~y=tx, ~x=-.ty), ~turn=pi)
      grows(mesh, ~vertices=2 * n + 2, ~indices=6 * n)
      let last = ref(pair(0, -.ty, tx))
      for index in 1 to n - 2 {
        let (ax, ay) = tangent(index - 1)
        let (bx, by) = tangent(index)
        let dot = ax *. bx +. ay *. by
        if dot > sharp {
          let mx = -.ay -. by
          let my = ax +. bx
          let length = Math.sqrt(mx *. mx +. my *. my)
          let scale = 1. /. Math.max(0.5, (mx *. -.by +. my *. bx) /. length)
          let next = pair(index, mx /. length *. scale, my /. length *. scale)
          joins(last.contents, next)
          last := next
        } else {
          let into = pair(index, -.ay, ax)
          joins(last.contents, into)
          let cross = ax *. by -. ay *. bx
          let turn = Math.atan2(~y=cross, ~x=dot)
          // The outer side is the one the line turns away from.
          let side = cross > 0. ? -1. : 1.
          let p = point(index)
          at(index)
          fan(mesh, shown.contents, p.x, p.y, ~from=Math.atan2(~y=side *. ax, ~x=-.side *. ay), ~turn)
          grows(mesh, ~vertices=2 * n + 2, ~indices=6 * n)
          last := pair(index, -.by, bx)
        }
      }
      let (tx, ty) = tangent(n - 2)
      let end = pair(n - 1, -.ty, tx)
      joins(last.contents, end)
      let p = point(n - 1)
      at(n - 1)
      fan(mesh, shown.contents, p.x, p.y, ~from=Math.atan2(~y=tx, ~x=-.ty), ~turn=-.pi)
    }
  }
  n == 0 ? from : alongs->Array.getUnsafe(n - 1)
}

/** The points of a cubic, until the control points are within `tolerance`
 * of the chord. The first point is left to the caller. */
let rec flattens = (c: Ink.cubic, tolerance, depth, out: array<Gesture.spot>) => {
  let dx = c.p3.x -. c.p0.x
  let dy = c.p3.y -. c.p0.y
  let length = Math.sqrt(dx *. dx +. dy *. dy)
  let off = (p: Ink.point) =>
    length < 1e-9
      ? Math.hypot(p.x -. c.p0.x, p.y -. c.p0.y)
      : Math.abs((p.x -. c.p0.x) *. dy -. (p.y -. c.p0.y) *. dx) /. length
  if depth >= 12 || Math.max(off(c.c1), off(c.c2)) <= tolerance {
    out->Array.push({x: c.p3.x, y: c.p3.y})
  } else {
    let mid = (a: Ink.point, b: Ink.point): Ink.point => {x: (a.x +. b.x) /. 2., y: (a.y +. b.y) /. 2., p: 1.}
    let ab = mid(c.p0, c.c1)
    let bc = mid(c.c1, c.c2)
    let cd = mid(c.c2, c.p3)
    let abc = mid(ab, bc)
    let bcd = mid(bc, cd)
    let middle = mid(abc, bcd)
    flattens({...c, c1: ab, c2: abc, p3: middle}, tolerance, depth + 1, out)
    flattens({...c, p0: middle, c1: bcd, c2: cd}, tolerance, depth + 1, out)
  }
}

/** A line as points in pad units. */
let pointsOf = (line: Ink.line) =>
  switch line {
  | Single(one) => [({x: one.x, y: one.y}: Gesture.spot)]
  | Straight(points) => points->Array.map((p): Gesture.spot => {x: p.x, y: p.y})
  | Bezier(curves) =>
    switch curves->Array.get(0) {
    | None => []
    | Some(first) => {
        let out: array<Gesture.spot> = [{x: first.p0.x, y: first.p0.y}]
        curves->Array.forEach(c => flattens(c, tolerance, 0, out))
        out
      }
    }
  }

/** Where a vertex lies on the pad: its center, plus its direction times its
 * half width. */
let placeOf = (mesh: mesh, index): Gesture.spot => {
  let get = k => TypedArray.get(mesh.f, index * floats + k)->Option.getOr(0.)
  let reach = Math.abs(get(4)) *. get(5)
  {x: get(0) +. get(2) *. reach, y: get(1) +. get(3) *. reach}
}

/** The triangles from index `start`, `count` indices, that hold the point. */
let holding = (mesh: mesh, ~start=0, ~count=mesh.count, point: Gesture.spot) => {
  let found = ref(0)
  let index = ref(start)
  while index.contents + 2 < start + count {
    let at = k => placeOf(mesh, TypedArray.get(mesh.indices, index.contents + k)->Option.getOr(0))
    let a = at(0)
    let b = at(1)
    let c = at(2)
    let side = (p: Gesture.spot, q: Gesture.spot) => (q.x -. p.x) *. (point.y -. p.y) -. (q.y -. p.y) *. (point.x -. p.x)
    let ab = side(a, b)
    let bc = side(b, c)
    let ca = side(c, a)
    if (ab >= 0. && bc >= 0. && ca >= 0.) || (ab <= 0. && bc <= 0. && ca <= 0.) {
      found := found.contents + 1
    }
    index := index.contents + 3
  }
  found.contents
}

/** One of the triangles holds the point. */
let covers = (mesh: mesh, ~start=0, ~count=mesh.count, point) => holding(mesh, ~start, ~count, point) > 0
