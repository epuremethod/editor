// The tray: the pen's palette, as a pure state machine. Sixteen wells in two
// rows and one row of tools float over the page. A well holds a color, a
// brush, or the two, and it can hold options. A tap gives the pen what the
// well holds. A hold opens the ring of the well: the pen is in the band of
// hues on the well's color, and three discs inside the circle clear the
// well, set its line, or show more options. The view's timers send `Held`
// and `Again`, so the machine needs no clock.

type spot = Gesture.spot

/** A color is "#rrggbbaa", `text` for the text color of the theme, or a
 * place of the Teacher colors. A well with a width holds a brush: its opacity is 1 when it gives none. */
type well = Ink.well = {
  color?: string,
  width?: float,
  opacity?: float,
  pressure?: bool,
  drop?: string,
}

/** What the pen holds now. */
type pen = {color: string, width: float, opacity: float, pressure: bool}

type tool = Undo | Redo | Eraser | Paint | Pressure | Picker | Settings

/** The cells of the row that Settings opens. */
type extra = Hand | Theme | Form | Water | Drop

type cell = Well(int) | Tool(tool) | Extra(extra) | Grip

/** An option of More. */
type opt = PressureOn | PressureOff | Keep | Clean | Refill

/** A disc inside the circle. */
type choice = Clear | Line | More

type size = {width: float, height: float}

let text = "text"

let side = 36.
let cols = 8
let rows = 2
let grip = 18.

/** A pointer that moves farther than this, in pixels, does not tap. */
let slop = 6.

/** The ms a pointer stays still before its hold counts. The pen on a well
 * has no stroke to wait for. A finger may still drag the tray. */
let holdOf = (cell: cell, kind: Gesture.kind) =>
  switch (cell, kind) {
  | (Well(_), Pen) => 150
  | _ => Rings.hold
  }

/** The ms between two steps of undo or redo while its cell is held. */
let again = 170

let disc = 15.
let discFrom = 40.
let discApart = 0.9

/** The room that the circle needs under the pen, in pixels. */
let room = 2. *. Rings.apexBack +. 1.5 *. Rings.depth +. 20.

let opacityDead = 12.
let opacityStep = 9.
let opacityBy = 0.05
let widthStep = Rings.double /. 4.

let tools = [Undo, Redo, Eraser, Paint, Pressure, Picker, Settings]

/** The row that Settings opens: the theme shows when the host gives its
 * switch, and the water and the drop with wet paper. */
let extras = (~wet, ~themeSwitch) => [
  Hand,
  Form,
  ...(themeSwitch ? [Theme] : []),
  ...(wet ? [Water, Drop] : []),
]

let options = (~wet) => [PressureOn, PressureOff, ...(wet ? [Keep, Clean, Refill] : [])]

let drops = ["keep", "clean", "refill"]

/** The pickers of a color: the rings, and the fixed Teacher colors. */
let pickers = ["R", "T"]

let size = (~panel): size => {
  width: side *. Int.toFloat(cols) +. grip,
  height: side *. Int.toFloat(rows + 1 + (panel ? 1 : 0)),
}

/** The tray inside the window. */
let placed = (at: spot, ~window: size, ~panel): spot => {
  let {width, height} = size(~panel)
  {
    x: Rings.clamp(at.x, 0., Math.max(0., window.width -. width)),
    y: Rings.clamp(at.y, 0., Math.max(0., window.height -. height)),
  }
}

let wells = rows * cols

/** The first tray: the text color, the accent, red, blue and amber, then
 * three brushes and a highlighter in the second row. */
let first = (): array<option<well>> => {
  let red = "#e5484dff"
  let blue = "#3e8ef7ff"
  let amber = "#f5a524ff"
  let colors = [text, Ink.accent, red, blue, amber]->Array.map(color => Some({color: color}))
  let brushes = [1.5, 3., 8.]->Array.map(width => Some({width, opacity: 1.}))
  Array.fromInitializer(~length=wells, index =>
    if index < 5 {
      colors->Array.getUnsafe(index)
    } else if index >= cols && index < cols + 3 {
      brushes->Array.getUnsafe(index - cols)
    } else if index == cols + 3 {
      Some({color: amber, width: 16., opacity: 0.35})
    } else {
      None
    }
  )
}

let isEmpty = (well: well) =>
  well.color == None && well.width == None && well.pressure == None && well.drop == None

/** A well with nothing left in it is empty. */
let kept = (well: well) => isEmpty(well) ? None : Some(well)

let opacityOf = (well: well) => well.opacity->Option.getOr(1.)

// What a well shows.

type picture = Dot | Square(string) | Diagonal | Horizontal(string)

let picture = (well: option<well>) =>
  switch well {
  | Some({color, width: _}) => Horizontal(color)
  | Some({width: _}) => Diagonal
  | Some({color}) => Square(color)
  | _ => Dot
  }

let thin = 1.
let thick = 14.
let finest = 0.5
let widest = 1600.

/** The thickness of the line that a well shows, in pixels. It grows with
 * the logarithm of the width, so the thinnest line shows and the widest
 * still looks like a line. */
let thickness = (width: float) =>
  Rings.clamp(
    thin +. (thick -. thin) *. Math.log(width /. finest) /. Math.log(widest /. finest),
    thin,
    thick,
  )

let trimmed = (value: float, digits) =>
  value->Float.toPrecision(~digits)->Float.fromString->Option.getOr(value)->Float.toString

/** A width in few characters: .0625, 1.25, 32, 800, 1.6k. */
let short = (width: float) =>
  if width >= 1000. {
    trimmed(width /. 1000., 2) ++ "k"
  } else {
    let number = trimmed(width, 3)
    number->String.startsWith("0.") ? number->String.slice(~start=1) : number
  }

/** The pen has all that the well holds. `same` says whether two colors show
 * the same. */
let has = (well: well, pen: pen, ~same: (string, string) => bool) =>
  (well.color != None || well.width != None) &&
  well.color->Option.mapOr(true, color => same(color, pen.color)) &&
  well.width->Option.mapOr(true, width => width == pen.width && opacityOf(well) == pen.opacity)

// The width.

let widthAt = (step: int) =>
  Rings.thinnest *.
  Math.pow(2., ~exp=Math.floor(Int.toFloat(step) /. 4.)) *.
  (1. +. Int.toFloat(mod(mod(step, 4) + 4, 4)) /. 4.)

/** The width some steps away from the step nearest to a width: four steps
 * in each octave from 0.0625, with no widest one. */
let stepWidth = (width: float, steps: int) => {
  let near =
    Math.round(4. *. Math.log2(Math.max(width, Rings.thinnest) /. Rings.thinnest))->Float.toInt
  let nearest =
    [-2, -1, 0, 1, 2]
    ->Array.map(offset => near + offset)
    ->Array.reduce(near, (best, step) =>
      Math.abs(widthAt(step) -. width) < Math.abs(widthAt(best) -. width) ? step : best
    )
  widthAt(Math.Int.max(0, nearest + steps))
}

// The ring of a well.

type line = {at: spot, base: float, alpha: float, width: float, opacity: float}

type phase =
  /** The rings of hue, strength and lightness. `value` is the color the pen
   * reached, or none where the well keeps its color. `on` is the disc under
   * the pen. */
  | Coloring({rings: array<Rings.ring>, value: option<Color.t>, on: option<choice>})
  /** Line: the line shows at `at`, where the pen touched the disc. */
  | Lining(line)
  /** More: the options around a center ahead of the pen. */
  | Choosing({center: spot, on: option<opt>})

type menu = {
  well: int,
  /** Where the pen touched the well, in window pixels. */
  origin: spot,
  /** 1 when the circle goes down from the pen, -1 when it goes up. */
  way: float,
  discs: array<(choice, spot)>,
  /** Where the pen is. */
  at: spot,
  phase: phase,
}

/** What the machine reads of the pad. `color` is the color of a well as it
 * shows, or the pen's when the well has none. `fixed` wells take no hold:
 * the Teacher colors. */
type context = {
  hand: string,
  form: string,
  gaps: bool,
  wet: bool,
  window: size,
  wells: array<option<well>>,
  pen: pen,
  color: int => Color.t,
  fixed: int => bool,
}

let wellAt = (context: context, index) => context.wells[index]->Option.flatMap(well => well)

/** The place of each option of More around its center, as a direction of
 * the six hexagons from the top. A left hand mirrors them. */
let directionOf = (opt: opt, ~hand) => {
  let right = switch opt {
  | PressureOn => 0
  | Refill => 1
  | Keep => 3
  | Clean => 4
  | PressureOff => 5
  }
  hand == "left" ? mod(6 - right, 6) : right
}

let opens = (well: int, at: spot, context: context): menu => {
  let way = at.y +. room < context.window.height ? 1. : -1.
  let center: spot = {x: at.x, y: at.y +. way *. (Rings.apexBack +. Rings.depth /. 2.)}
  let mirror = context.hand == "left" ? -1. : 1.
  let discs = [Clear, Line, More]->Array.mapWithIndex((choice, index) => {
    let angle = Int.toFloat(index - 1) *. discApart *. mirror
    (
      choice,
      (
        {
          x: center.x +. Math.sin(angle) *. discFrom,
          y: center.y -. way *. Math.cos(angle) *. discFrom,
        }: spot
      ),
    )
  })
  {
    well,
    origin: at,
    way,
    discs,
    at,
    phase: Coloring({
      rings: [
        {
          apex: center,
          dir: {x: 0., y: -.way},
          param: H,
          base: context.color(well),
          reach: Math.Constants.pi,
        },
      ],
      value: None,
      on: None,
    }),
  }
}

let moves = (menu: menu, p: spot, context: context): menu => {
  let phase = switch menu.phase {
  | Coloring({rings}) => {
      let disc =
        rings->Array.length == 1
          ? menu.discs->Array.find(((_, at)) => Rings.dist(p, at) < disc +. 2.)
          : None
      switch disc {
      | Some((More, _)) =>
        Choosing({
          center: Rings.add(p, Rings.scale(Rings.unit(Rings.sub(p, menu.origin)), Rings.ahead)),
          on: None,
        })
      | Some((Line, _)) => {
          let (width, opacity) = switch wellAt(context, menu.well) {
          | Some({width} as well) => (width, opacityOf(well))
          | _ => (context.pen.width, context.pen.opacity)
          }
          Lining({at: p, base: width, alpha: opacity, width, opacity})
        }
      | Some((Clear, _)) => Coloring({rings, value: None, on: Some(Clear)})
      | None => {
          let (rings, value) = Rings.rings(rings, p, ~form=context.form, ~gaps=context.gaps)
          let keeps =
            rings->Array.length == 1 &&
              (Rings.dist(p, menu.origin) < Rings.keep ||
                Rings.inRing(rings->Array.getUnsafe(0), p).forward < 0.)
          Coloring({rings, value: keeps ? None : Some(value), on: None})
        }
      }
    }
  | Lining({at, base, alpha}) => {
      let width = stepWidth(base, Math.trunc((at.y -. p.y) /. widthStep)->Float.toInt)
      let dx = p.x -. at.x
      let past = (dx < 0. ? -1. : 1.) *. Math.max(0., Math.abs(dx) -. opacityDead)
      let opacity =
        Math.round(
          Rings.clamp(alpha +. Math.trunc(past /. opacityStep) *. opacityBy, Rings.leastOpacity, 1.) *. 100.,
        ) /. 100.
      Lining({at, base, alpha, width, opacity})
    }
  | Choosing({center}) => {
      let v = Rings.sub(p, center)
      let on = switch Rings.compassCell(center, p) {
      | Some(direction) if Rings.hexOffset(v.x, v.y) < Rings.hop +. 1. =>
        options(~wet=context.wet)->Array.find(opt => directionOf(opt, ~hand=context.hand) == direction)
      | _ => None
      }
      Choosing({center, on})
    }
  }
  {...menu, at: p, phase}
}

// The machine.

type pointer = {id: int, kind: Gesture.kind, x: float, y: float}

type event =
  | Down(pointer, cell)
  | Move(pointer)
  | Up(pointer)
  | Cancel(pointer)
  /** The pointer stayed still for `holdOf` its cell. */
  | Held(int)
  /** The pointer stayed `again` ms more on undo or redo. */
  | Again(int)

type state =
  | Idle
  | Pressing({id: int, kind: Gesture.kind, cell: cell, start: spot})
  | Carrying({id: int, last: spot})
  | Repeating({id: int, tool: tool})
  | Open({id: int, menu: menu})
  /** The pointer left its cell: it does nothing until it lifts. */
  | Spent({id: int})

type action =
  /** A tap: the pen takes what the well holds, or an empty well takes the
   * pen's color. */
  | Takes(int)
  /** The well and the pen take a color. */
  | Colors(int, Color.t)
  /** The well and the pen take a brush: a width and an opacity. */
  | Brushes(int, float, float)
  | Clears(int)
  /** The option goes on the well and on the pen, or off the well that has it. */
  | Options(int, opt)
  | Acts(tool)
  | Flips(extra)
  /** The tray moves by this much, in pixels. */
  | Carries(float, float)

let spotOf = (pointer: pointer): spot => {x: pointer.x, y: pointer.y}

let lifts = (menu: menu) =>
  switch menu.phase {
  | Coloring({on: Some(Clear)}) => [Clears(menu.well)]
  | Coloring({value: Some(color)}) => [Colors(menu.well, color)]
  // A lift with no move is a tap.
  | Coloring(_) => Rings.dist(menu.at, menu.origin) < Rings.keep ? [Takes(menu.well)] : []
  | Lining({width, opacity}) => [Brushes(menu.well, width, opacity)]
  | Choosing({on: Some(opt)}) => [Options(menu.well, opt)]
  | Choosing(_) => []
  }

let step = (state: state, event: event, context: context): (state, array<action>) =>
  switch (state, event) {
  | (Idle, Down(pointer, cell)) => (
      Pressing({id: pointer.id, kind: pointer.kind, cell, start: spotOf(pointer)}),
      [],
    )
  | (Pressing({id, kind, cell, start}), Move(pointer)) if pointer.id == id =>
    if Rings.dist(spotOf(pointer), start) <= slop {
      (state, [])
    } else if kind == Touch || cell == Grip {
      (Carrying({id, last: spotOf(pointer)}), [Carries(pointer.x -. start.x, pointer.y -. start.y)])
    } else {
      (Spent({id: id}), [])
    }
  | (Carrying({id, last}), Move(pointer)) if pointer.id == id => (
      Carrying({id, last: spotOf(pointer)}),
      [Carries(pointer.x -. last.x, pointer.y -. last.y)],
    )
  | (Pressing({id, cell, start}), Held(held)) if held == id =>
    switch cell {
    | Well(index) if !context.fixed(index) => (Open({id, menu: opens(index, start, context)}), [])
    | Tool((Undo | Redo) as tool) => (Repeating({id, tool}), [Acts(tool)])
    | _ => (state, [])
    }
  | (Repeating({id, tool}), Again(held)) if held == id => (state, [Acts(tool)])
  | (Open({id, menu}), Move(pointer)) if pointer.id == id => (
      Open({id, menu: moves(menu, spotOf(pointer), context)}),
      [],
    )
  | (Open({id, menu}), Up(pointer)) if pointer.id == id => (Idle, lifts(menu))
  | (Pressing({id, cell}), Up(pointer)) if pointer.id == id => (
      Idle,
      switch cell {
      | Well(index) => [Takes(index)]
      | Tool(tool) => [Acts(tool)]
      | Extra(extra) => [Flips(extra)]
      | Grip => []
      },
    )
  | (Carrying({id}) | Repeating({id}) | Spent({id}), Up(pointer)) if pointer.id == id => (Idle, [])
  | (
      Pressing({id}) | Carrying({id}) | Repeating({id}) | Open({id}) | Spent({id}),
      Cancel(pointer),
    ) if pointer.id == id => (Idle, [])
  | _ => (state, [])
  }

/** The open ring, if one is. */
let menuOf = (state: state) =>
  switch state {
  | Open({menu}) => Some(menu)
  | _ => None
  }

// Saved wells.

/** The color of a place of the Teacher colors: it follows the theme and
 * the page. */
let teacher = (place: int) => `teacher:${place->Int.toString}`

let teacherOf = (color: string) =>
  color->String.startsWith("teacher:")
    ? color->String.slice(~start=8)->Int.fromString->Option.flatMap(place => place >= 0 && place < 5 ? Some(place) : None)
    : None

/** A color as a well or the pen holds one. */
let isColor = (value: string) => value == text || Ink.hex(value) || teacherOf(value) != None

/** A saved well, of any shape: a wrong part reads as none. */
let readWell = (value: JSON.t): option<well> =>
  switch value {
  | Object(fields) => {
      let color = switch fields->Dict.get("color") {
      | Some(String(color)) if isColor(color) => Some(color)
      | _ => None
      }
      let number = (name, low, high) =>
        switch fields->Dict.get(name) {
        | Some(Number(value)) if value >= low && value <= high => Some(value)
        | _ => None
        }
      let width = number("width", Rings.thinnest, infinity)
      let pressure = switch fields->Dict.get("pressure") {
      | Some(Boolean(on)) => Some(on)
      | _ => None
      }
      let drop = switch fields->Dict.get("drop") {
      | Some(String(drop)) if drops->Array.includes(drop) => Some(drop)
      | _ => None
      }
      kept({
        ?color,
        ?width,
        opacity: ?(width == None ? None : number("opacity", Rings.leastOpacity, 1.)),
        ?pressure,
        ?drop,
      })
    }
  | _ => None
  }

/** Saved wells, of any shape: anything but a list of sixteen reads as the
 * first tray. */
let readWells = (value: JSON.t): array<option<well>> =>
  switch value {
  | Array(saved) if saved->Array.length == wells => saved->Array.map(readWell)
  | _ => first()
  }

/** A saved place, or none: the view then puts the tray in its first corner. */
let readPlace = (value: JSON.t): option<Ink.place> =>
  switch value {
  | Object(fields) =>
    switch (fields->Dict.get("x"), fields->Dict.get("y")) {
    | (Some(Number(x)), Some(Number(y))) => Some({x, y})
    | _ => None
    }
  | _ => None
  }
