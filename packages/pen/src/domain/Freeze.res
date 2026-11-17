// Safari on the iPad can stop every touch of a page, the pencil's and the
// fingers'. The pencil's hover goes on, and each lost touch shows as a stop
// of the hover: a short pause, then the hover goes on a few pixels away.
// Measured on an iPad, a hover with no freeze never stopped more than four
// times in a row, and every freeze stopped five times or more.

/** A stop is a pause of the hover from this many ms to this many ms. */
let shortest = 90.
let longest = 600.

/** In a stop the pen moves at least this many CSS pixels, and less than
 * this. Nearer, the pen rests; farther, it went somewhere else. */
let nearest = 2.
let farthest = 100.

/** This many stops in a row, with no contact of the pen, freeze the touches. */
let stops = 5

type hover = {x: float, y: float, t: float}

/** The pen's last hover, and the stops since its last contact. */
type t = {last: option<hover>, run: int}

let start: t = {last: None, run: 0}

let frozen = (watch: t) => watch.run >= stops

let isPen = (pointer: Gesture.pointer) => pointer.kind == Pen && pointer.mouse != Some(true)

let stopped = (a: hover, b: hover) => {
  let pause = b.t -. a.t
  let moved = Math.hypot(b.x -. a.x, b.y -. a.y)
  pause >= shortest && pause <= longest && moved >= nearest && moved < farthest
}

/** Only the pen counts. A contact of the pen starts the count again, and
 * any other event of the pen breaks the hover. */
let hears = (watch: t, event: Gesture.event): t =>
  switch event {
  | Down(pointer) if isPen(pointer) => start
  | Move(pointer) if isPen(pointer) && Gesture.touches(pointer) => start
  | Move({x, y, t: ?Some(t)} as pointer) if isPen(pointer) => {
      let hover = {x, y, t}
      switch watch.last {
      | Some(last) if stopped(last, hover) => {last: Some(hover), run: watch.run + 1}
      | _ => {...watch, last: Some(hover)}
      }
    }
  | Move(pointer) | Up(pointer) | Cancel(pointer) if isPen(pointer) => {...watch, last: None}
  | _ => watch
  }
