// How an atom sits in its block, the same for every format: a float to one
// side, a width and a rotation. The core stores it as a JSON object and
// never reads it. A key this module does not know, or a value of the wrong
// kind, is ignored when read and kept when written.

type side = Left | Right

type t = {float?: side, width?: string, rotate?: int}

let none: t = {float: ?None}

let sideOf = (json: option<JSON.t>) =>
  switch json {
  | Some(String("left")) => Some(Left)
  | Some(String("right")) => Some(Right)
  | _ => None
  }

let sideName = side =>
  switch side {
  | Left => "left"
  | Right => "right"
  }

let read = (placement: dict<JSON.t>): t => {
  float: ?sideOf(placement->Dict.get("float")),
  width: ?switch placement->Dict.get("width") {
  | Some(String(width)) => Some(width)
  | _ => None
  },
  rotate: ?switch placement->Dict.get("rotate") {
  | Some(Number(turn)) if Math.floor(turn) == turn => Some(Float.toInt(turn))
  | _ => None
  },
}

// The stored object with the placement over it. Only a key whose read value
// changed is written, so a value this module cannot read stays until that
// key is set.
let write = (stored: dict<JSON.t>, placement: t): dict<JSON.t> => {
  let was = read(stored)
  let next = Dict.copy(stored)
  let put = (key, before, after, json) =>
    if before != after {
      switch after {
      | Some(value) => next->Dict.set(key, json(value))
      | None => next->Dict.delete(key)
      }
    }
  put("float", was.float, placement.float, side => JSON.String(sideName(side)))
  put("width", was.width, placement.width, width => JSON.String(width))
  put("rotate", was.rotate, placement.rotate, turn => JSON.Number(Int.toFloat(turn)))
  next
}
