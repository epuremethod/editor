// What the scenarios share: a host that keeps the pad's settings and hears
// their changes, a pad on it, and the pointer events of a pen and of
// fingers, in screen points.

/** The host: the settings it saved, and every change it heard. */
type host = {mutable saved: option<JSON.t>, heard: array<JSON.t>}

let host = (): host => {saved: None, heard: []}

/** A pad made from what the host saved, that tells the host each change. */
let pad = (host: host) =>
  Pad.make(
    ~settings=?host.saved,
    ~onSettings=json => {
      host.saved = Some(json)
      host.heard->Array.push(json)
    },
  )

/** "x,y x,y …" as points, at full pressure. */
let points = (text: string): array<Ink.point> =>
  text
  ->String.trim
  ->String.split(" ")
  ->Array.filter(word => word != "")
  ->Array.map(word =>
    switch word->String.split(",")->Array.map(Float.fromString) {
    | [Some(x), Some(y)] => ({x, y, p: 1.}: Ink.point)
    | _ => JsError.throwWithMessage(`not a point: ${word}`)
    }
  )

let written = (points: array<Ink.point>) =>
  points
  ->Array.map(point => `${Ink.number(point.x)},${Ink.number(point.y)}`)
  ->Array.join(" ")

let pen = 1
let fingers = ref(10)

let pointer = (~id, ~kind, ~x, ~y, ~pressure=1., ~t=?): Gesture.pointer => {id, kind, x, y, pressure, ?t}

/** The pen draws through screen points. */
let draws = (pad: Pad.t, points: array<Ink.point>) =>
  points->Array.forEachWithIndex((point, index) => {
    let at = pointer(~id=pen, ~kind=Pen, ~x=point.x, ~y=point.y, ~pressure=point.p)
    pad.takes(index == 0 ? Down(at) : Move(at))
    if index == points->Array.length - 1 {
      pad.takes(Up(at))
    }
  })

let finger = () => {
  fingers := fingers.contents + 1
  fingers.contents
}

let taps = (pad: Pad.t, x, y) => {
  let id = finger()
  pad.takes(Down(pointer(~id, ~kind=Touch, ~x, ~y)))
  pad.takes(Up(pointer(~id, ~kind=Touch, ~x, ~y)))
}

let drags = (pad: Pad.t, (x0, y0), (x1, y1)) => {
  let id = finger()
  pad.takes(Down(pointer(~id, ~kind=Touch, ~x=x0, ~y=y0)))
  [0.25, 0.5, 0.75, 1.]->Array.forEach(t =>
    pad.takes(Move(pointer(~id, ~kind=Touch, ~x=x0 +. (x1 -. x0) *. t, ~y=y0 +. (y1 -. y0) *. t)))
  )
  pad.takes(Up(pointer(~id, ~kind=Touch, ~x=x1, ~y=y1)))
}

/** One finger goes from one screen point to another in that many ms,
 * stays still for `rest` ms, then lifts. */
let flicks = (pad: Pad.t, (x0, y0), (x1, y1), ~ms, ~rest=0.) => {
  let id = finger()
  pad.takes(Down(pointer(~id, ~kind=Touch, ~x=x0, ~y=y0, ~t=0.)))
  [0.25, 0.5, 0.75, 1.]->Array.forEach(t =>
    pad.takes(
      Move(pointer(~id, ~kind=Touch, ~x=x0 +. (x1 -. x0) *. t, ~y=y0 +. (y1 -. y0) *. t, ~t=ms *. t)),
    )
  )
  pad.takes(Up(pointer(~id, ~kind=Touch, ~x=x1, ~y=y1, ~t=ms +. rest)))
}

/** One animation frame, in ms. */
let frame = 16.

/** The glide runs for that many ms, frame by frame. */
let waits = (pad: Pad.t, ms) => {
  let left = ref(ms)
  while left.contents > 0. {
    pad.glides(Math.min(frame, left.contents))
    left := left.contents -. frame
  }
}

/** The glide runs until it stops, or for one minute at most. */
let glidesToEnd = (pad: Pad.t) => {
  let left = ref(60000.)
  while pad.glide->Option.isSome && left.contents > 0. {
    pad.glides(frame)
    left := left.contents -. frame
  }
}

/** Two fingers go from a0 and b0 to a1 and b1, one after the other. */
let pinches = (pad: Pad.t, (a0x, a0y), (b0x, b0y), (a1x, a1y), (b1x, b1y)) => {
  let a = finger()
  let b = finger()
  pad.takes(Down(pointer(~id=a, ~kind=Touch, ~x=a0x, ~y=a0y)))
  pad.takes(Down(pointer(~id=b, ~kind=Touch, ~x=b0x, ~y=b0y)))
  pad.takes(Move(pointer(~id=a, ~kind=Touch, ~x=a1x, ~y=a1y)))
  pad.takes(Move(pointer(~id=b, ~kind=Touch, ~x=b1x, ~y=b1y)))
  pad.takes(Up(pointer(~id=a, ~kind=Touch, ~x=a1x, ~y=a1y)))
  pad.takes(Up(pointer(~id=b, ~kind=Touch, ~x=b1x, ~y=b1y)))
}

let only = (pad: Pad.t) =>
  switch pad.strokes {
  | [one] => one
  | strokes => JsError.throwWithMessage(`expected one stroke, the pad has ${strokes->Array.length->Int.toString}`)
  }

/** One finger goes through screen points, from its first to its last, and
 * lifts unless told not to. */
let traces = (pad: Pad.t, points: array<Ink.point>, ~lifts=true) => {
  let id = finger()
  points->Array.forEachWithIndex((point, index) => {
    let at = pointer(~id, ~kind=Touch, ~x=point.x, ~y=point.y)
    pad.takes(index == 0 ? Down(at) : Move(at))
  })
  if lifts {
    points->Array.at(-1)->Option.forEach(last => pad.takes(Up(pointer(~id, ~kind=Touch, ~x=last.x, ~y=last.y))))
  }
}

/** The pen goes down and stays still until the view's timer says it was
 * held, then lifts when told to. */
let penHolds = (pad: Pad.t, x, y, ~lifts) => {
  pad.takes(Down(pointer(~id=pen, ~kind=Pen, ~x, ~y)))
  pad.takes(Held(pen))
  if lifts {
    pad.takes(Up(pointer(~id=pen, ~kind=Pen, ~x, ~y)))
  }
}

let penMoves = (pad: Pad.t, x, y) => pad.takes(Move(pointer(~id=pen, ~kind=Pen, ~x, ~y)))

/** The pen moves from a point to another, and the timer comes while it is
 * still down. */
let penMovesThenHeld = (pad: Pad.t, (x0, y0), (x1, y1)) => {
  pad.takes(Down(pointer(~id=pen, ~kind=Pen, ~x=x0, ~y=y0)))
  pad.takes(Move(pointer(~id=pen, ~kind=Pen, ~x=x1, ~y=y1)))
  pad.takes(Held(pen))
}

/** One finger goes down and stays still until the view's timer says it
 * was held, then lifts when told to. */
let holds = (pad: Pad.t, x, y, ~lifts) => {
  let id = finger()
  pad.takes(Down(pointer(~id, ~kind=Touch, ~x, ~y)))
  pad.takes(Held(id))
  if lifts {
    pad.takes(Up(pointer(~id, ~kind=Touch, ~x, ~y)))
  }
}
