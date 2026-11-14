// The gestures, as a pure state machine: a pointer event and the view in,
// a new state and the pad's actions out. The pen writes. One finger taps
// or drags, and its first move says if it goes mostly up or down. The pen
// held still opens the rings. Two fingers pan
// and zoom. A touch while the pen writes is a palm, and is ignored until it
// lifts.

type kind = Pen | Touch

/** A pointer on the screen, in CSS pixels from the pad's top left. */
type pointer = {
  id: int,
  kind: kind,
  x: float,
  y: float,
  pressure: float,
  t?: float,
  altitude?: float,
  azimuth?: float,
}

/** Cancel: the browser took the pointer back, as Safari can do with the
 * pen. Held: the pen has been down long enough, as the view's timer says, so
 * the machine needs no clock. */
type event = Down(pointer) | Move(pointer) | Up(pointer) | Cancel(pointer) | Held(int)

type view = {x: float, y: float, zoom: float}

type spot = {x: float, y: float}

/** Two fingers, where they started and where they are, and the view
 * when they started. */
type pinch = {a: int, b: int, a0: spot, b0: spot, a1: spot, b1: spot, view: view}

type state =
  | Idle
  /** The pen writes. `still` is true until it leaves the hold's tolerance. */
  | Writing({pen: int, start: spot, still: bool})
  /** One finger is down: a tap until it moves farther than a few pixels.
   * `at` is the time of `last`, and `speed` the finger's, in CSS pixels per
   * ms. `waits` is true while a drag that started up or down may still turn
   * into a loop. */
  | Pressing({
      finger: int,
      start: spot,
      last: spot,
      moved: bool,
      at: option<float>,
      speed: spot,
      waits: bool,
    })
  /** Two fingers: the view follows them from where they started. */
  | Pinching(pinch)
  /** A finger stays after a pinch: it does nothing until it lifts. */
  | Lingering({finger: int})
  /** A pen held still opened the rings: it moves in them until it lifts. */
  | Holding({holder: int})

type action =
  /** The pen starts, extends or ends a stroke, in pad units. */
  | Starts(Ink.point)
  | Extends(Ink.point)
  | Ends
  /** One finger taps at a point of the pad. */
  | Taps(spot)
  /** One finger starts to drag from a point of the pad, mostly up or down
   * or not, then moves by a distance in pad units, then lifts at a speed in
   * CSS pixels per ms. */
  | Grabs(spot, bool)
  /** The drag that started up or down turns sideways near its start: it
   * is a loop. The spot is how far it went before, in pad units. */
  | Loops(spot)
  | Drags(spot)
  | Drops(spot)
  /** The view the fingers ask for. */
  | Views(view)
  /** The pen was held still: the stroke of that contact goes away. */
  | Discards
  /** A pen held still opens the rings around it, in CSS pixels. */
  | Rings(spot)
  /** That pen moves in the rings, in CSS pixels, and lifts to choose. A
   * cancel closes them with no choice. */
  | Navigates(spot, float)
  | Chooses
  | Closes

/** A finger moves farther than this, in CSS pixels, to drag and not tap. */
let slop = 6.

/** A pen that stays this close to its first contact, in CSS pixels, is still
 * held: a resting Apple Pencil shakes by a pixel or two. */
let penHold = 5.

/** A move is mostly up or down when it is this many times its move sideways. */
let upright = 2.

/** A drag that started up or down turns into a loop while the finger is
 * this close to its start, in CSS pixels, and goes sideways more than
 * `drift` times as far as up or down. A loop around a word often starts
 * straight down. */
let settle = 100.
let drift = 0.5

/** A finger that rests this long, in ms, before it lifts has no speed. */
let rest = 80.

let still: spot = {x: 0., y: 0.}

let smallest = 0.1
let largest = 8.

let toPad = (view: view, x, y): spot => {x: view.x +. x /. view.zoom, y: view.y +. y /. view.zoom}

let spotOf = (pointer: pointer): spot => {x: pointer.x, y: pointer.y}

/** The pen's point on the pad. */
let pointOf = (view: view, pointer: pointer): Ink.point => {
  let at = toPad(view, pointer.x, pointer.y)
  {
    x: at.x,
    y: at.y,
    p: pointer.pressure,
    t: ?pointer.t,
    altitude: ?pointer.altitude,
    azimuth: ?pointer.azimuth,
  }
}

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

/** The finger's speed after a move, smoothed over the moves before. */
let sped = (speed: spot, last: spot, at, now: spot, t) =>
  switch (at, t) {
  | (Some(at), Some(t)) if t > at => {
      let ms = t -. at
      {x: 0.8 *. (now.x -. last.x) /. ms +. 0.2 *. speed.x, y: 0.8 *. (now.y -. last.y) /. ms +. 0.2 *. speed.y}
    }
  | _ => speed
  }

/** The speed a finger lifts at: none after a rest, or with no clock. */
let liftSpeed = (speed, at, t) =>
  switch (at, t) {
  | (Some(at), Some(t)) if t -. at <= rest => speed
  | _ => still
  }

let writes = (pen: pointer) => Writing({pen: pen.id, start: spotOf(pen), still: true})

let moves = (state: state, event: event, view: view): (state, array<action>) =>
  switch (state, event) {
  // The pen always writes, and ends whatever the fingers did. A new touch
  // of the pen ends the stroke before it, even when that stroke's up has
  // not come yet: Safari can send it late, or as a cancel.
  | (Writing(_), Down({kind: Pen} as pen)) => (writes(pen), [Ends, Starts(pointOf(view, pen))])
  | (Pressing({moved: true}), Down({kind: Pen} as pen)) => (writes(pen), [Drops(still), Starts(pointOf(view, pen))])
  | (Holding(_), Down({kind: Pen} as pen)) => (writes(pen), [Closes, Starts(pointOf(view, pen))])
  | (_, Down({kind: Pen} as pen)) => (writes(pen), [Starts(pointOf(view, pen))])
  | (Writing({pen, start, still}), Move(pointer)) if pointer.id == pen => {
      let stays = still && Math.hypot(pointer.x -. start.x, pointer.y -. start.y) <= penHold
      (stays == still ? state : Writing({pen, start, still: stays}), [Extends(pointOf(view, pointer))])
    }
  // Only a timer from the first contact comes here: a pause in the middle of
  // a stroke opens nothing.
  | (Writing({pen, start, still: true}), Held(id)) if id == pen =>
    (Holding({holder: pen}), [Discards, Rings(start)])
  | (Writing({pen}), Up(pointer)) if pointer.id == pen => (Idle, [Ends])
  | (Writing(_), _) => (state, [])

  // One finger.
  | (Idle, Down({kind: Touch} as finger)) =>
    let at = spotOf(finger)
    (
      Pressing({
        finger: finger.id,
        start: at,
        last: at,
        moved: false,
        at: finger.t,
        speed: still,
        waits: false,
      }),
      [],
    )
  | (Pressing({finger, start, last, moved, at, speed, waits}), Move(pointer))
    if pointer.id == finger => {
      let now = spotOf(pointer)
      let speed = sped(speed, last, at, now, pointer.t)
      let (dx, dy) = (now.x -. start.x, now.y -. start.y)
      if moved {
        let delta: spot = {x: (now.x -. last.x) /. view.zoom, y: (now.y -. last.y) /. view.zoom}
        let near = waits && Math.hypot(dx, dy) < settle
        let turns = near && Math.abs(dx) > drift *. Math.abs(dy)
        let went: spot = {x: (last.x -. start.x) /. view.zoom, y: (last.y -. start.y) /. view.zoom}
        (
          Pressing({finger, start, last: now, moved, at: pointer.t, speed, waits: near && !turns}),
          turns ? [Loops(went), Drags(delta)] : [Drags(delta)],
        )
      } else if Math.hypot(dx, dy) > slop {
        let delta: spot = {x: dx /. view.zoom, y: dy /. view.zoom}
        let up = Math.abs(dy) > upright *. Math.abs(dx)
        (
          Pressing({finger, start, last: now, moved: true, at: pointer.t, speed, waits: up}),
          [Grabs(toPad(view, start.x, start.y), up), Drags(delta)],
        )
      } else {
        (state, [])
      }
    }
  | (Holding({holder}), Move(pointer)) if pointer.id == holder => (
      state,
      [Navigates(spotOf(pointer), pointer.t->Option.getOr(0.))],
    )
  | (Holding({holder}), Up(pointer)) if pointer.id == holder => (Idle, [Chooses])
  | (Pressing({finger, start, moved, at, speed}), Up(pointer)) if pointer.id == finger =>
    (Idle, moved ? [Drops(liftSpeed(speed, at, pointer.t))] : [Taps(toPad(view, start.x, start.y))])
  | (Pressing({finger, last, moved}), Down({kind: Touch} as second)) => {
      let a0 = last
      let b0 = spotOf(second)
      (
        Pinching({a: finger, b: second.id, a0, b0, a1: a0, b1: b0, view}),
        moved ? [Drops(still)] : [],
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
  | Pressing({finger, moved}) if pointer.id == finger => (Idle, moved ? [Drops(still)] : [])
  | Pinching({a, b}) if pointer.id == a => (Lingering({finger: b}), [])
  | Pinching({a, b}) if pointer.id == b => (Lingering({finger: a}), [])
  | Lingering({finger}) if pointer.id == finger => (Idle, [])
  | Holding({holder}) if pointer.id == holder => (Idle, [Closes])
  | _ => (state, [])
  }

let step = (state: state, event: event, view: view): (state, array<action>) =>
  switch event {
  | Cancel(pointer) => cancels(state, pointer)
  | _ => moves(state, event, view)
  }
