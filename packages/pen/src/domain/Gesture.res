// The gestures, as a pure state machine: a pointer event and the view in,
// a new state and the pad's actions out. The pen writes. One finger taps
// or drags, or is held still to open the circle of dots. Two fingers pan
// and zoom. A touch while the pen writes is a palm, and is ignored until it
// lifts.

type kind = Pen | Touch

/** A pointer on the screen, in CSS pixels from the pad's top left. */
type pointer = {id: int, kind: kind, x: float, y: float, pressure: float}

/** Cancel: the browser took the pointer back, as Safari can do with the
 * pen. Held: the finger has been down half a second, as the view's timer
 * says, so the machine needs no clock. */
type event = Down(pointer) | Move(pointer) | Up(pointer) | Cancel(pointer) | Held(int)

type view = {x: float, y: float, zoom: float}

type spot = {x: float, y: float}

/** Two fingers, where they started and where they are, and the view
 * when they started. */
type pinch = {a: int, b: int, a0: spot, b0: spot, a1: spot, b1: spot, view: view}

type state =
  | Idle
  | Writing({pen: int})
  /** One finger is down: a tap until it moves farther than a few pixels. */
  | Pressing({finger: int, start: spot, last: spot, moved: bool})
  /** Two fingers: the view follows them from where they started. */
  | Pinching(pinch)
  /** A finger stays after a pinch: it does nothing until it lifts. */
  | Lingering({finger: int})
  /** A finger held still opened the circle: it does nothing until it
   * lifts. */
  | Holding({finger: int})

type action =
  /** The pen starts, extends or ends a stroke, in pad units. */
  | Starts(Ink.point)
  | Extends(Ink.point)
  | Ends
  /** One finger taps at a point of the pad. */
  | Taps(spot)
  /** One finger starts to drag from a point of the pad, then moves by a
   * distance in pad units, then lifts. */
  | Grabs(spot)
  | Drags(spot)
  | Drops
  /** The view the fingers ask for, not yet kept to the top left corner. */
  | Views(view)
  /** A finger held still opens the circle of dots around it, in CSS
   * pixels. */
  | Rings(spot)

/** A finger moves farther than this, in CSS pixels, to drag and not tap. */
let slop = 6.

let smallest = 0.25
let largest = 8.

let toPad = (view: view, x, y): spot => {x: view.x +. x /. view.zoom, y: view.y +. y /. view.zoom}

let spotOf = (pointer: pointer): spot => {x: pointer.x, y: pointer.y}

/** The view that keeps the pad point under the fingers' first middle
 * under their middle now, at the zoom their spread gives. */
let pinched = (view: view, a0: spot, b0: spot, a1: spot, b1: spot) => {
  let middle = (a: spot, b: spot): spot => {x: (a.x +. b.x) /. 2., y: (a.y +. b.y) /. 2.}
  let apart = (a: spot, b: spot) => Math.max(1., Math.hypot(a.x -. b.x, a.y -. b.y))
  let m0 = middle(a0, b0)
  let m1 = middle(a1, b1)
  let zoom = Math.max(smallest, Math.min(largest, view.zoom *. apart(a1, b1) /. apart(a0, b0)))
  let anchor = toPad(view, m0.x, m0.y)
  {x: anchor.x -. m1.x /. zoom, y: anchor.y -. m1.y /. zoom, zoom}
}

let moves = (state: state, event: event, view: view): (state, array<action>) =>
  switch (state, event) {
  // The pen always writes, and ends whatever the fingers did. A new touch
  // of the pen ends the stroke before it, even when that stroke's up has
  // not come yet: Safari can send it late, or as a cancel.
  | (Writing(_), Down({kind: Pen} as pen)) => {
      let at = toPad(view, pen.x, pen.y)
      (Writing({pen: pen.id}), [Ends, Starts({x: at.x, y: at.y, p: pen.pressure})])
    }
  | (Pressing({moved: true}), Down({kind: Pen} as pen)) => {
      let at = toPad(view, pen.x, pen.y)
      (Writing({pen: pen.id}), [Drops, Starts({x: at.x, y: at.y, p: pen.pressure})])
    }
  | (_, Down({kind: Pen} as pen)) => {
      let at = toPad(view, pen.x, pen.y)
      (Writing({pen: pen.id}), [Starts({x: at.x, y: at.y, p: pen.pressure})])
    }
  | (Writing({pen}), Move(pointer)) if pointer.id == pen => {
      let at = toPad(view, pointer.x, pointer.y)
      (state, [Extends({x: at.x, y: at.y, p: pointer.pressure})])
    }
  | (Writing({pen}), Up(pointer)) if pointer.id == pen => (Idle, [Ends])
  | (Writing(_), _) => (state, [])

  // One finger.
  | (Idle, Down({kind: Touch} as finger)) =>
    let at = spotOf(finger)
    (Pressing({finger: finger.id, start: at, last: at, moved: false}), [])
  | (Pressing({finger, start, last, moved}), Move(pointer)) if pointer.id == finger => {
      let now = spotOf(pointer)
      if moved {
        let delta: spot = {x: (now.x -. last.x) /. view.zoom, y: (now.y -. last.y) /. view.zoom}
        (Pressing({finger, start, last: now, moved}), [Drags(delta)])
      } else if Math.hypot(now.x -. start.x, now.y -. start.y) > slop {
        let delta: spot = {x: (now.x -. start.x) /. view.zoom, y: (now.y -. start.y) /. view.zoom}
        (
          Pressing({finger, start, last: now, moved: true}),
          [Grabs(toPad(view, start.x, start.y)), Drags(delta)],
        )
      } else {
        (state, [])
      }
    }
  | (Pressing({finger, start, moved: false}), Held(id)) if id == finger =>
    (Holding({finger: finger}), [Rings(start)])
  | (Holding({finger}), Up(pointer)) if pointer.id == finger => (Idle, [])
  | (Pressing({finger, start, moved}), Up(pointer)) if pointer.id == finger =>
    (Idle, moved ? [Drops] : [Taps(toPad(view, start.x, start.y))])
  | (Pressing({finger, last, moved}), Down({kind: Touch} as second)) => {
      let a0 = last
      let b0 = spotOf(second)
      (
        Pinching({a: finger, b: second.id, a0, b0, a1: a0, b1: b0, view}),
        moved ? [Drops] : [],
      )
    }

  // Two fingers.
  | (Pinching(pinch), Move(pointer)) if pointer.id == pinch.a || pointer.id == pinch.b => {
      let next =
        pointer.id == pinch.a
          ? {...pinch, a1: spotOf(pointer)}
          : {...pinch, b1: spotOf(pointer)}
      (Pinching(next), [Views(pinched(next.view, next.a0, next.b0, next.a1, next.b1))])
    }
  | (Pinching({a, b}), Up(pointer)) if pointer.id == a => (Lingering({finger: b}), [])
  | (Pinching({a, b}), Up(pointer)) if pointer.id == b => (Lingering({finger: a}), [])
  | (Lingering({finger}), Up(pointer)) if pointer.id == finger => (Idle, [])

  | _ => (state, [])
  }

/** A cancel keeps what the pointer did: the stroke stays, a drag is
 * dropped, and a finger that did not move does not tap. */
let cancels = (state: state, pointer: pointer) =>
  switch state {
  | Writing({pen}) if pointer.id == pen => (Idle, [Ends])
  | Pressing({finger, moved}) if pointer.id == finger => (Idle, moved ? [Drops] : [])
  | Pinching({a, b}) if pointer.id == a => (Lingering({finger: b}), [])
  | Pinching({a, b}) if pointer.id == b => (Lingering({finger: a}), [])
  | Lingering({finger}) if pointer.id == finger => (Idle, [])
  | Holding({finger}) if pointer.id == finger => (Idle, [])
  | _ => (state, [])
  }

let step = (state: state, event: event, view: view): (state, array<action>) =>
  switch event {
  | Cancel(pointer) => cancels(state, pointer)
  | _ => moves(state, event, view)
  }
