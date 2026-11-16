// The board of paint: a grid of cells, each empty or holding a color. The
// pen lays paint with a round brush. Along a stroke, the brush takes some of
// the paint under its center at each touch and lays some of its own, less
// toward its edge, so two colors fuse more with each pass. The eraser
// empties the cells in its band. The board keeps the sRGB bytes of each cell
// beside its color: the view draws them, and the host saves them.

type spot = Gesture.spot

/** The pixels of one cell. */
let cell = 3.

let cols = 96
let rows = 48

/** The size of the board in pixels: as wide as a row of wells. */
let width = cell *. Int.toFloat(cols)
let height = cell *. Int.toFloat(rows)

/** The pixels from the pen to the edge of its brush. */
let brush = 10.

/** The pixels between two touches of the brush along a stroke. */
let step = 2.

/** The share of the paint under it that the brush takes at each touch. */
let pickup = 0.1

/** The share of its paint that the brush lays on paint at each touch, at its
 * center. */
let lay = 0.2

/** `rgba` holds four bytes for each cell, in rows: an empty cell is all 0. */
type t = {cells: array<option<Color.t>>, rgba: Uint8ClampedArray.t}

let make = (): t => {
  cells: Array.make(~length=cols * rows, None),
  rgba: Uint8ClampedArray.fromLength(cols * rows * 4),
}

@get_index external byte: (Uint8ClampedArray.t, int) => int = ""
@set_index external setByte: (Uint8ClampedArray.t, int, int) => unit = ""

let isEmpty = (board: t) => board.cells->Array.every(cell => cell == None)

/** The index of the cell under a point of the board, if the point is on it. */
let indexAt = (p: spot) => {
  let cx = Math.floor(p.x /. cell)->Float.toInt
  let cy = Math.floor(p.y /. cell)->Float.toInt
  cx < 0 || cy < 0 || cx >= cols || cy >= rows ? None : Some(cy * cols + cx)
}

let at = (board: t, p: spot) => indexAt(p)->Option.flatMap(index => board.cells->Array.getUnsafe(index))

let sets = (board: t, index, color: Color.t) => {
  board.cells->Array.setUnsafe(index, Some(color))
  let shown = Color.shown(color)
  Color.linear(shown.l, shown.c, shown.h)->Array.forEachWithIndex((value, k) =>
    board.rgba->setByte(
      4 * index + k,
      Math.round(Color.toScreen(Math.max(0., Math.min(1., value))) *. 255.)->Float.toInt,
    )
  )
  board.rgba->setByte(4 * index + 3, 255)
}

let empties = (board: t, index) => {
  board.cells->Array.setUnsafe(index, None)
  for k in 0 to 3 {
    board.rgba->setByte(4 * index + k, 0)
  }
}

let mix = (a, b, t) => a +. (b -. a) *. t

/** A painter's mix of a share w of color b into color a. The lightness moves
 * in a straight line. The hue turns the short way, and each color pulls it
 * by its chroma, so a grey does not move the hue. The chroma is the mean of
 * two mixes: one along the turn of the hue, which keeps it, and one straight
 * through Oklab, which loses it between far hues. So yellow and blue give a
 * green, weaker than both, and two opposite colors give a dull color. */
let blend = (a: Color.t, b: Color.t, w) => {
  let pull = w *. b.c
  let total = (1. -. w) *. a.c +. pull
  let turn = Float.mod(b.h -. a.h +. 540., 360.) -. 180.
  let h = total > 1e-6 ? Float.mod(a.h +. turn *. pull /. total +. 360., 360.) : a.h
  let radians = (color: Color.t) => color.h *. Math.Constants.pi /. 180.
  let straight = Math.hypot(
    mix(a.c *. Math.cos(radians(a)), b.c *. Math.cos(radians(b)), w),
    mix(a.c *. Math.sin(radians(a)), b.c *. Math.sin(radians(b)), w),
  )
  let l = mix(a.l, b.l, w)
  ({l, c: Color.fit(l, (mix(a.c, b.c, w) +. straight) /. 2., h), h}: Color.t)
}

/** One touch of the brush: it takes some of the paint under its center,
 * then lays its paint, whole on an empty cell and in part on paint, less
 * toward its edge. Answers the brush after the touch. */
let dab = (board: t, color: Color.t, p: spot) => {
  let color = switch at(board, p) {
  | Some(under) => blend(color, under, pickup)
  | None => color
  }
  let x = p.x /. cell
  let y = p.y /. cell
  let r = brush /. cell
  for cy in Math.Int.max(0, Math.floor(y -. r)->Float.toInt) to Math.Int.min(rows - 1, Math.ceil(y +. r)->Float.toInt) {
    for cx in Math.Int.max(0, Math.floor(x -. r)->Float.toInt) to Math.Int.min(cols - 1, Math.ceil(x +. r)->Float.toInt) {
      let d = Math.hypot(Int.toFloat(cx) +. 0.5 -. x, Int.toFloat(cy) +. 0.5 -. y)
      if d <= r {
        let index = cy * cols + cx
        sets(
          board,
          index,
          switch board.cells->Array.getUnsafe(index) {
          | Some(old) => blend(old, color, lay *. (1. -. d /. r))
          | None => color
          },
        )
      }
    }
  }
  color
}

/** The brush from a to b, a touch every `step` pixels after a. Answers the
 * brush at b. */
let smear = (board: t, color: Color.t, a: spot, b: spot) => {
  let count = Math.ceil(Math.hypot(b.x -. a.x, b.y -. a.y) /. step)->Float.toInt
  let color = ref(color)
  for k in count > 0 ? 1 : 0 to count {
    let t = count > 0 ? Int.toFloat(k) /. Int.toFloat(count) : 0.
    color := dab(board, color.contents, {x: mix(a.x, b.x, t), y: mix(a.y, b.y, t)})
  }
  color.contents
}

let toSegment = (p: spot, a: spot, b: spot) => {
  let dx = b.x -. a.x
  let dy = b.y -. a.y
  let length = dx *. dx +. dy *. dy
  let t = length > 0. ? Math.max(0., Math.min(1., ((p.x -. a.x) *. dx +. (p.y -. a.y) *. dy) /. length)) : 0.
  Math.hypot(p.x -. a.x -. t *. dx, p.y -. a.y -. t *. dy)
}

/** The eraser from a to b: the cells whose center is in its band, of this
 * width, go empty. The band is at least one cell wide on each side. */
let rub = (board: t, a: spot, b: spot, width) => {
  let reach = Math.max(width /. 2., cell)
  let first = value => Math.floor((value -. reach) /. cell)->Float.toInt
  let last = value => Math.ceil((value +. reach) /. cell)->Float.toInt
  for cy in Math.Int.max(0, first(Math.min(a.y, b.y))) to Math.Int.min(rows - 1, last(Math.max(a.y, b.y))) {
    for cx in Math.Int.max(0, first(Math.min(a.x, b.x))) to Math.Int.min(cols - 1, last(Math.max(a.x, b.x))) {
      let index = cy * cols + cx
      let middle: spot = {x: (Int.toFloat(cx) +. 0.5) *. cell, y: (Int.toFloat(cy) +. 0.5) *. cell}
      if board.cells->Array.getUnsafe(index) != None && toSegment(middle, a, b) <= reach {
        empties(board, index)
      }
    }
  }
}

// The saved board: base64 of runs of cells, row after row. A run starts with
// one byte. Below 128, it is that many empty cells plus one. From 128, it is
// that many painted cells minus 127, each in three sRGB bytes.

let toBase64: array<int> => string = %raw(`bytes => {
  let text = ""
  for (let i = 0; i < bytes.length; i += 8192) text += String.fromCharCode.apply(null, bytes.slice(i, i + 8192))
  return btoa(text)
}`)

let ofBase64: string => array<int> = %raw(`text => Array.from(atob(text), one => one.charCodeAt(0))`)

/** The board as text: an empty board is "". */
let encode = (board: t) =>
  if isEmpty(board) {
    ""
  } else {
    let bytes = []
    let count = cols * rows
    let index = ref(0)
    while index.contents < count {
      let start = index.contents
      let painted = board.cells->Array.getUnsafe(start) != None
      while (
        index.contents < count &&
        index.contents - start < 128 &&
        (board.cells->Array.getUnsafe(index.contents) != None) == painted
      ) {
        index := index.contents + 1
      }
      let length = index.contents - start
      if painted {
        bytes->Array.push(127 + length)
        for one in start to index.contents - 1 {
          for k in 0 to 2 {
            bytes->Array.push(board.rgba->byte(4 * one + k))
          }
        }
      } else {
        bytes->Array.push(length - 1)
      }
    }
    toBase64(bytes)
  }

/** A board from its text. Text of another shape, or of another number of
 * cells, reads as an empty board. */
let decode = (text: string) => {
  let board = make()
  let bytes = try ofBase64(text) catch {
  | _ => []
  }
  let count = cols * rows
  let index = ref(0)
  let read = ref(0)
  let wrong = ref(false)
  while !wrong.contents && read.contents < bytes->Array.length {
    let head = bytes->Array.getUnsafe(read.contents)
    read := read.contents + 1
    if head < 128 {
      index := index.contents + head + 1
    } else {
      let length = head - 127
      if index.contents + length > count || read.contents + 3 * length > bytes->Array.length {
        wrong := true
      } else {
        for one in 0 to length - 1 {
          let at = read.contents + 3 * one
          let (r, g, b) = (bytes->Array.getUnsafe(at), bytes->Array.getUnsafe(at + 1), bytes->Array.getUnsafe(at + 2))
          let cell = index.contents + one
          board.cells->Array.setUnsafe(cell, Some(Color.ofBytes(r, g, b)))
          board.rgba->setByte(4 * cell, r)
          board.rgba->setByte(4 * cell + 1, g)
          board.rgba->setByte(4 * cell + 2, b)
          board.rgba->setByte(4 * cell + 3, 255)
        }
        index := index.contents + length
        read := read.contents + 3 * length
      }
    }
    if index.contents > count {
      wrong := true
    }
  }
  wrong.contents || index.contents != count ? make() : board
}
