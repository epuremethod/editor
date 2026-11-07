// A recorded case: the raw pointer events of a few strokes, with their
// time, as the pad received them. The lab replays a case into a pad, at
// its real speed or at once, to compare the ways to draw the ink.

type event = {
  /** "down", "move", "up" or "cancel". */
  kind: string,
  id: int,
  /** "pen", "touch" or "mouse". */
  pointer: string,
  /** CSS pixels from the pad's top left. */
  x: float,
  y: float,
  p: float,
  /** Milliseconds from the start of the recording. */
  t: float,
}

type screen = {width: float, height: float}

type t = {
  name: string,
  screen: screen,
  view: Gesture.view,
  events: array<event>,
}

let pointerOf = (event: event): Gesture.pointer => {
  id: event.id,
  kind: event.pointer == "touch" ? Touch : Pen,
  x: event.x,
  y: event.y,
  pressure: event.pointer == "mouse" ? 0.5 : event.p,
}

let gestureOf = (event: event): option<Gesture.event> => {
  let pointer = pointerOf(event)
  switch event.kind {
  | "down" => Some(Down(pointer))
  | "move" => Some(Move(pointer))
  | "up" => Some(Up(pointer))
  | "cancel" => Some(Cancel(pointer))
  | _ => None
  }
}

/** Safari's coalesced events overlap: each batch repeats the last points
 * of the batch before it. A move is kept only if it is newer than the last
 * event kept for its pointer. */
let fresh = (events: array<event>) => {
  let last = Dict.make()
  events->Array.filter(event => {
    let key = event.id->Int.toString
    switch event.kind {
    | "move" =>
      switch last->Dict.get(key) {
      | Some(before) if event.t <= before => false
      | _ => {
          last->Dict.set(key, event.t)
          true
        }
      }
    | _ => {
        last->Dict.set(key, event.t)
        true
      }
    }
  })
}

/** The case's duration, in milliseconds. */
let duration = (case: t) => case.events->Array.at(-1)->Option.mapOr(0., event => event.t)

/** The pad sees the events up to `until` milliseconds, from a blank page
 * at the case's view. */
let replays = (pad: Pad.t, case: t, ~until: float) => {
  pad.clears()
  pad.view = case.view
  case.events
  ->fresh
  ->Array.forEach(event =>
    if event.t <= until {
      gestureOf(event)->Option.forEach(pad.takes)
    }
  )
}
