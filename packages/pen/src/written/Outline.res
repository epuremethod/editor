// The outline of a filled sign. An SVG path becomes points through a
// transform, and its contours become one outline for a paint area of the
// pen. The pen fills an area by its even-odd count, so each contour is
// closed, and the step from the first contour to each other one goes out
// and back: the two crossings of a step cancel, and a hole stays empty.

type point = (float, float)

/** An affine transform, as in SVG: [a, b, c, d, e, f]. */
type matrix = array<float>

type box = {left: float, right: float, top: float, bottom: float}

let at = (m: matrix, k) => m->Array.getUnsafe(k)

let placed = (m: matrix, (x, y): point): point => (
  at(m, 0) *. x +. at(m, 2) *. y +. at(m, 4),
  at(m, 1) *. x +. at(m, 3) *. y +. at(m, 5),
)

/** `m` after `n`: a point goes through `n`, then through `m`. */
let times = (m: matrix, n: matrix): matrix => [
  at(m, 0) *. at(n, 0) +. at(m, 2) *. at(n, 1),
  at(m, 1) *. at(n, 0) +. at(m, 3) *. at(n, 1),
  at(m, 0) *. at(n, 2) +. at(m, 2) *. at(n, 3),
  at(m, 1) *. at(n, 2) +. at(m, 3) *. at(n, 3),
  at(m, 0) *. at(n, 4) +. at(m, 2) *. at(n, 5) +. at(m, 4),
  at(m, 1) *. at(n, 4) +. at(m, 3) *. at(n, 5) +. at(m, 5),
]

/** The points of a cubic after its start, until its controls lie within
 * `tolerance` of the chord. */
let rec cubic = (p0: point, c1: point, c2: point, p3: point, ~tolerance, ~depth=0, out) => {
  let ((x0, y0), (x3, y3)) = (p0, p3)
  let (dx, dy) = (x3 -. x0, y3 -. y0)
  let length = Math.hypot(dx, dy)
  let off = ((x, y): point) =>
    length < 1e-9
      ? Math.hypot(x -. x0, y -. y0)
      : Math.abs((x -. x0) *. dy -. (y -. y0) *. dx) /. length
  if depth >= 12 || Math.max(off(c1), off(c2)) <= tolerance {
    out->Array.push(p3)
  } else {
    let mid = ((ax, ay): point, (bx, by): point) => ((ax +. bx) /. 2., (ay +. by) /. 2.)
    let ab = mid(p0, c1)
    let bc = mid(c1, c2)
    let cd = mid(c2, p3)
    let abc = mid(ab, bc)
    let bcd = mid(bc, cd)
    let middle = mid(abc, bcd)
    cubic(p0, ab, abc, middle, ~tolerance, ~depth=depth + 1, out)
    cubic(middle, bcd, cd, p3, ~tolerance, ~depth=depth + 1, out)
  }
}

let tokensOf: string => array<string> = %raw(`d =>
  d.match(/[MmLlHhVvCcSsQqTtZzAa]|-?(?:\d+\.?\d*|\.\d+)(?:e[-+]?\d+)?/g) ?? []`)

/** The contours of an SVG path, through `matrix`, as points that stay
 * within `tolerance` of its curves, in the units after the transform. */
let contours = (d: string, ~matrix: matrix, ~tolerance): array<array<point>> => {
  let tokens = tokensOf(d)
  let found = []
  let current = ref([])
  let index = ref(0)
  let command = ref("M")
  // The pen's place and the last control, in the path's own units.
  let pen = ref((0., 0.))
  let start = ref((0., 0.))
  let control = ref((0., 0.))
  let closes = () => {
    if current.contents->Array.length >= 3 {
      found->Array.push(current.contents)
    }
    current := []
  }
  let number = () => {
    let token = tokens->Array.get(index.contents)->Option.getOr("0")
    index := index.contents + 1
    token->Float.fromString->Option.getOr(0.)
  }
  let relative = () => command.contents->String.toLowerCase == command.contents
  let pointOf = () => {
    let x = number()
    let y = number()
    if relative() {
      let (px, py) = pen.contents
      (px +. x, py +. y)
    } else {
      (x, y)
    }
  }
  // A contour that goes on after a close starts again at its start.
  let begins = () =>
    if current.contents->Array.length == 0 {
      current.contents->Array.push(placed(matrix, pen.contents))
    }
  let lineTo = (p: point) => {
    current.contents->Array.push(placed(matrix, p))
    pen := p
    control := p
  }
  let cubicTo = (c1: point, c2: point, p3: point) => {
    begins()
    cubic(
      placed(matrix, pen.contents),
      placed(matrix, c1),
      placed(matrix, c2),
      placed(matrix, p3),
      ~tolerance,
      current.contents,
    )
    pen := p3
    control := c2
  }
  let quadTo = (q: point, p3: point) => {
    let ((x0, y0), (qx, qy), (x3, y3)) = (pen.contents, q, p3)
    cubicTo(
      (x0 +. 2. /. 3. *. (qx -. x0), y0 +. 2. /. 3. *. (qy -. y0)),
      (x3 +. 2. /. 3. *. (qx -. x3), y3 +. 2. /. 3. *. (qy -. y3)),
      p3,
    )
    control := q
  }
  let mirrored = () => {
    let ((px, py), (cx, cy)) = (pen.contents, control.contents)
    (2. *. px -. cx, 2. *. py -. cy)
  }
  while index.contents < tokens->Array.length {
    let token = tokens->Array.getUnsafe(index.contents)
    let isCommand = token->String.match(/^[A-Za-z]$/)->Option.isSome
    if isCommand {
      index := index.contents + 1
      let last = command.contents->String.toUpperCase
      command := token
      // A smooth curve reflects only the control of a curve of its kind.
      switch (token->String.toUpperCase, last) {
      | ("S", "C" | "S") | ("T", "Q" | "T") => ()
      | _ => control := pen.contents
      }
    }
    switch command.contents->String.toUpperCase {
    | "Z" => {
        closes()
        pen := start.contents
        control := start.contents
        if !isCommand {
          index := index.contents + 1
        }
      }
    | "M" => {
        closes()
        let p = pointOf()
        start := p
        lineTo(p)
        // The pairs after a move are lines.
        command := (relative() ? "l" : "L")
      }
    | "L" => {
        begins()
        lineTo(pointOf())
      }
    | "H" => {
        let x = number()
        let (px, py) = pen.contents
        begins()
        lineTo((relative() ? px +. x : x, py))
      }
    | "V" => {
        let y = number()
        let (px, py) = pen.contents
        begins()
        lineTo((px, relative() ? py +. y : y))
      }
    | "C" => {
        let c1 = pointOf()
        let c2 = pointOf()
        cubicTo(c1, c2, pointOf())
      }
    | "S" => {
        let c1 = mirrored()
        let c2 = pointOf()
        cubicTo(c1, c2, pointOf())
      }
    | "Q" => {
        let q = pointOf()
        quadTo(q, pointOf())
      }
    | "T" => {
        let q = mirrored()
        quadTo(q, pointOf())
      }
    | "A" => {
        // No source of Written draws an arc: an arc is drawn as its chord.
        index := index.contents + 5
        lineTo(pointOf())
      }
    | _ => index := index.contents + 1
    }
  }
  closes()
  found
}

/** A contour cut to a box: the part of it inside the box (Sutherland and
 * Hodgman). */
let clips = (contour: array<point>, box: box): array<point> => {
  let side = (points: array<point>, inside: point => bool, crossing: (point, point) => point) =>
    points->Array.flatMapWithIndex((p, k) => {
      let previous =
        points->Array.getUnsafe(mod(k + points->Array.length - 1, points->Array.length))
      switch (inside(previous), inside(p)) {
      | (true, true) => [p]
      | (true, false) => [crossing(previous, p)]
      | (false, true) => [crossing(previous, p), p]
      | (false, false) => []
      }
    })
  let alongX = (((ax, ay), (bx, by)), x) => (x, ay +. (by -. ay) *. (x -. ax) /. (bx -. ax))
  let alongY = (((ax, ay), (bx, by)), y) => (ax +. (bx -. ax) *. (y -. ay) /. (by -. ay), y)
  let cut = contour
  let cut = side(cut, ((x, _)) => x >= box.left, (a, b) => alongX((a, b), box.left))
  let cut = side(cut, ((x, _)) => x <= box.right, (a, b) => alongX((a, b), box.right))
  let cut = side(cut, ((_, y)) => y >= box.top, (a, b) => alongY((a, b), box.top))
  side(cut, ((_, y)) => y <= box.bottom, (a, b) => alongY((a, b), box.bottom))
}

/** The contours as one outline: each one closed, and reached from the
 * start of the first one and left back to it. */
let joins = (contours: array<array<point>>): array<point> =>
  switch contours->Array.filter(contour => contour->Array.length >= 3) {
  | [] => []
  | kept => {
      let anchor = kept->Array.getUnsafe(0)->Array.getUnsafe(0)
      let out = []
      // The pen counts a triangle of three equal points as holding every
      // point: no point repeats the one before it.
      let adds = (p: point) =>
        switch out->Array.at(-1) {
        | Some(last) if last == p => ()
        | _ => out->Array.push(p)
        }
      kept->Array.forEachWithIndex((contour, k) => {
        contour->Array.forEach(adds)
        adds(contour->Array.getUnsafe(0))
        if k > 0 {
          adds(anchor)
        }
      })
      out
    }
  }

let boxOf = (outline: array<point>): box =>
  outline->Array.reduce({left: infinity, right: neg_infinity, top: infinity, bottom: neg_infinity}, (
    box,
    (x, y),
  ) => {
    left: Math.min(box.left, x),
    right: Math.max(box.right, x),
    top: Math.min(box.top, y),
    bottom: Math.max(box.bottom, y),
  })
