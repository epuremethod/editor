// What the scenarios share: a storage kept in memory, a pad on it, and
// the pointer events of a pen and of fingers, in screen points.

let storage = () => {
  let kept = Dict.make()
  let storage: Pad.storage = {
    read: key => kept->Dict.get(key),
    write: (key, value) => kept->Dict.set(key, value),
  }
  storage
}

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

let pointer = (~id, ~kind, ~x, ~y, ~pressure=1.): Gesture.pointer => {id, kind, x, y, pressure}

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

/** One finger goes through screen points, from its first to its last. */
let traces = (pad: Pad.t, points: array<Ink.point>) => {
  let id = finger()
  points->Array.forEachWithIndex((point, index) => {
    let at = pointer(~id, ~kind=Touch, ~x=point.x, ~y=point.y)
    pad.takes(index == 0 ? Down(at) : Move(at))
  })
  points->Array.at(-1)->Option.forEach(last => pad.takes(Up(pointer(~id, ~kind=Touch, ~x=last.x, ~y=last.y))))
}
