// A line of a line font made smooth: a centripetal Catmull-Rom curve
// through its points, told exactly as cubic Béziers. The curve goes through
// every point, and its centripetal knots keep it from looping or
// overshooting where the points are unevenly spaced. A point where the line
// turns sharply is a corner: the curve stops there and starts again.

/** A turn sharper than this, in degrees, is a corner. Hershey turns less
 * than 50° along its curves; its corners turn more than 60°. */
let corner = 60.

let pointOf = ((x, y): Outline.point): Ink.point => {x, y, p: 0.5, t: 0.}

let minus = ((ax, ay): Outline.point, (bx, by): Outline.point) => (ax -. bx, ay -. by)

/** The turn at `b`, from the way a to b to the way b to c, in degrees. */
let turn = (a, b, c) => {
  let (ux, uy) = minus(b, a)
  let (vx, vy) = minus(c, b)
  Math.abs(Math.atan2(~y=ux *. vy -. uy *. vx, ~x=ux *. vx +. uy *. vy)) *. 180. /. Math.Constants.pi
}

/** The cubic of a centripetal Catmull-Rom curve from p1 to p2, with p0
 * before and p3 after (Yuksel, Schaefer and Keyser 2011). */
let piece = (p0, p1, p2, p3): Ink.cubic => {
  let ((x0, y0), (x1, y1), (x2, y2), (x3, y3)) = (p0, p1, p2, p3)
  let d1 = Math.sqrt(Math.hypot(x1 -. x0, y1 -. y0))
  let d2 = Math.sqrt(Math.hypot(x2 -. x1, y2 -. y1))
  let d3 = Math.sqrt(Math.hypot(x3 -. x2, y3 -. y2))
  let c1 =
    d1 < 1e-9
      ? p1
      : {
          let k = 3. *. d1 *. (d1 +. d2)
          let a = 2. *. d1 *. d1 +. 3. *. d1 *. d2 +. d2 *. d2
          (
            (d1 *. d1 *. x2 -. d2 *. d2 *. x0 +. a *. x1) /. k,
            (d1 *. d1 *. y2 -. d2 *. d2 *. y0 +. a *. y1) /. k,
          )
        }
  let c2 =
    d3 < 1e-9
      ? p2
      : {
          let k = 3. *. d3 *. (d3 +. d2)
          let a = 2. *. d3 *. d3 +. 3. *. d3 *. d2 +. d2 *. d2
          (
            (d3 *. d3 *. x1 -. d2 *. d2 *. x3 +. a *. x2) /. k,
            (d3 *. d3 *. y1 -. d2 *. d2 *. y3 +. a *. y2) /. k,
          )
        }
  {p0: pointOf(p1), c1: pointOf(c1), c2: pointOf(c2), p3: pointOf(p2), from: 0, to: 0}
}

/** The point beyond `a`, away from `b`: an end of a run goes straight on. */
let beyond = ((ax, ay): Outline.point, (bx, by): Outline.point) => (2. *. ax -. bx, 2. *. ay -. by)

/** A line of points as the pen draws it: one point, or curves. */
let line = (points: array<Outline.point>): Ink.line => {
  let points = points->Array.filterWithIndex((p, k) => k == 0 || points->Array.getUnsafe(k - 1) != p)
  let n = points->Array.length
  let at = k => points->Array.getUnsafe(k)
  switch n {
  | 0 => Straight([])
  | 1 => Single(pointOf(at(0)))
  | _ => {
      // A closed line with no corner where it closes goes on through its
      // start: its ends take their neighbours from the other end.
      let loops = n >= 4 && at(0) == at(n - 1) && turn(at(n - 2), at(0), at(1)) <= corner
      let corners =
        Array.fromInitializer(~length=n, k =>
          k == 0 || k == n - 1 || turn(at(k - 1), at(k), at(k + 1)) > corner
        )
      let before = k =>
        switch (k, corners->Array.getUnsafe(k)) {
        | (0, _) if loops => at(n - 2)
        | (_, true) => beyond(at(k), at(k + 1))
        | _ => at(k - 1)
        }
      let after = k =>
        switch (k, corners->Array.getUnsafe(k)) {
        | (k, _) if k == n - 1 && loops => at(1)
        | (_, true) => beyond(at(k), at(k - 1))
        | _ => at(k + 1)
        }
      Bezier(
        Array.fromInitializer(~length=n - 1, k => piece(before(k), at(k), at(k + 1), after(k + 1))),
      )
    }
  }
}
