// The tray: the pen's palette, as a pure state machine. Sixteen wells in two
// rows and one row of tools float over the page. Under the Board, a board of
// paint sits above the wells. A well holds a color, a brush, or the two, and
// it can hold options. A tap gives the pen what the well holds. A second
// touch of the pen on the same well, soon after the tap, opens the tools of
// the well: hexagons glued around the pen set its line, put an option on it,
// or clear it. A hold opens only colors: the ring of
// the well, with the pen in the band of hues on the well's color. Each
// crossing of an edge of the band, out of it or toward its center, opens a
// new ring for the next stage with the color the pen reached, and the ring
// before goes away. Under All colors, a hold opens glued hexagons in place of
// the ring. The Picker cell opens a hexagon for each palette around the pen,
// and they stay open until the next touch. Every choice has the one form of
// `Around`. The view's timers send `Held` and
// `Again`, and the pointers carry their time, so the machine needs no clock.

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
type extra = Hand | Theme | Water | Drop

type cell = Well(int) | Tool(tool) | Extra(extra) | Grip | Palette(string) | Board

/** An option that a well can hold. */
type opt = PressureOn | PressureOff | Keep | Clean | Refill

/** A hexagon of the tools of a well. Drop opens the options of the drop
 * around it. */
type choice = Line | Opt(opt) | Clear | Drop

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

/** The ms after the lift of a tap within which a touch of the pen on the
 * same well opens its tools. */
let twice = 300.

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
  ...(themeSwitch ? [Theme] : []),
  ...(wet ? [Water, Drop] : []),
]

/** The tools of a well, in their order. */
let choices = (~wet) => [Line, Opt(PressureOn), Opt(PressureOff), Clear, ...(wet ? [Drop] : [])]

let dropChoices = [Opt(Keep), Opt(Clean), Opt(Refill)]

/** The look of every hexagon of a choice, the palettes and the tools: the
 * grey of the theme, the sign in the text color, and a thin outline. The view
 * names its class after it. */
let look = "sober"

let drops = ["keep", "clean", "refill"]

/** A palette of the Picker cell: the letter that the settings save, its
 * sign, and its direction around the pen for a right hand. */
type palette = {picker: string, sign: string, direction: int}

let palettes = [
  {picker: "T", sign: "teacher", direction: 4},
  {picker: "R", sign: "ring", direction: 0},
  {picker: "P", sign: "hexagon", direction: 1},
  {picker: "B", sign: "palette", direction: 5},
]

let pickers = palettes->Array.map(palette => palette.picker)

/** Settings is in the last column, under the last well. */
let columnOf = (tool: tool) => tool == Settings ? cols - 1 : tools->Array.indexOf(tool)

/** The dots of the circle that Settings shows. */
let dots = 6

let signOf = (tool: tool, ~picker) =>
  switch tool {
  | Undo => "undo"
  | Redo => "redo"
  | Eraser => "eraser"
  | Paint => "paint"
  | Pressure => "pressure on"
  | Picker => palettes->Array.find(palette => palette.picker == picker)->Option.mapOr("ring", palette => palette.sign)
  | Settings => "dots"
  }

let choiceSign = (choice: choice) =>
  switch choice {
  | Line => "line"
  | Opt(PressureOn) => "pressure on"
  | Opt(PressureOff) => "pressure off"
  | Opt(Keep) => "keep"
  | Opt(Clean) => "clean"
  | Opt(Refill) => "refill"
  | Clear => "clear"
  | Drop => "drop"
  }

/** The middle of a cell in the window, from the place of the tray. */
let middleOf = (~column, ~row, ~place: spot, ~hand): spot => {
  x: place.x +. (hand == "left" ? grip : 0.) +. (Int.toFloat(column) +. 0.5) *. side,
  y: place.y +. (Int.toFloat(row) +. 0.5) *. side,
}

/** The top left corner of the board of paint: above the wells. */
let boardAt = (~place: spot, ~hand): spot => {
  x: place.x +. (hand == "left" ? grip : 0.),
  y: place.y -. Board.height,
}

let size = (~panel): size => {
  width: side *. Int.toFloat(cols) +. grip,
  height: side *. Int.toFloat(rows + 1 + (panel ? 1 : 0)),
}

/** The tray inside the window, with the board above it when it shows. The
 * place is the top left corner of the wells. */
let placed = (at: spot, ~window: size, ~panel, ~board=false): spot => {
  let {width, height} = size(~panel)
  let top = board ? Board.height : 0.
  {
    x: Rings.clamp(at.x, 0., Math.max(0., window.width -. width)),
    y: Rings.clamp(at.y, top, Math.max(top, window.height -. height)),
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
  /** The ring of hue, strength or lightness. `value` is the color the pen
   * reached, or none where the well keeps its color: near the touch, before
   * any crossing. `crossed` says the pen crossed an edge of a band. */
  | Coloring({ring: Rings.ring, value: option<Color.t>, crossed: bool})
  /** All colors: the groups of hexagons that the pen opened, the last one
   * around the hexagon it reached. `value` is the color the pen reached, or
   * none while it is in the first hexagon. */
  | Hexagons({groups: array<Rings.group>, value: option<Color.t>})
  /** The tools of a well around the hexagon where the pen touched it, or
   * the options of the drop around the drop. `on` is the choice under the
   * pen. */
  | Tools({form: Around.t<choice>, on: option<choice>})
  /** Line: the line shows at `at`, where the pen entered its hexagon. */
  | Lining(line)

type menu = {
  well: int,
  /** Where the pen touched the well, in window pixels. */
  origin: spot,
  /** 1 when the circle goes down from the pen, -1 when it goes up. */
  way: float,
  /** Where the pen is. */
  at: spot,
  phase: phase,
}

/** What the machine reads of the pad. `color` is the color of a well as it
 * shows, or the pen's when the well has none. `fixed` wells take no hold:
 * the Teacher colors. */
type context = {
  hand: string,
  /** The place of the tray in the window. */
  place: spot,
  picker: string,
  gaps: bool,
  wet: bool,
  window: size,
  wells: array<option<well>>,
  pen: pen,
  color: int => Color.t,
  fixed: int => bool,
}

let wellAt = (context: context, index) => context.wells[index]->Option.flatMap(well => well)

/** A direction of the six hexagons from the top, for the hand that writes:
 * a left hand mirrors it. */
let mirrored = (direction, ~hand) => hand == "left" ? mod(6 - direction, 6) : direction

/** The direction of a choice around the pen for a right hand. No pressure
 * sits under the pressure. The options of the drop open past the drop, away
 * from the side the pen came from. */
let directionOf = (choice: choice) =>
  switch choice {
  | Line | Opt(Refill) => 0
  | Opt(PressureOn) => 1
  | Opt(PressureOff) => 2
  | Clear | Opt(Keep) => 4
  | Drop | Opt(Clean) => 5
  }

let formOf = (center: spot, choices, ~hand): Around.t<choice> => {
  center,
  items: choices->Array.map(choice => (choice, mirrored(directionOf(choice), ~hand))),
}

/** The tools of a well around the pen. Line is above the pen and under it:
 * a move that goes on up makes the line wider, and one that goes on down
 * makes it thinner. */
let toolsAround = (center: spot, ~wet, ~hand) => {
  let form = formOf(center, choices(~wet), ~hand)
  {...form, items: [...form.items, (Line, 3)]}
}

/** The hexagons of the palettes around the pen. */
let palettesAround = (center: spot, ~hand): Around.t<palette> => {
  center,
  items: palettes->Array.map(palette => (palette, mirrored(palette.direction, ~hand))),
}

/** The hexagons of All colors around a group: the color of each direction
 * fills its hexagon. */
let colorsAround = (group: Rings.group): Around.t<Color.t> => {
  center: group.at,
  items: Array.fromInitializer(~length=6, direction => (Rings.compassColor(group, direction), direction)),
}

/** 1 when the circle goes down from the pen, -1 when the window has no room
 * below. */
let wayOf = (at: spot, context: context) => at.y +. room < context.window.height ? 1. : -1.

/** The center of the circle of the first ring. */
let centerOf = (at: spot, way) => ({x: at.x, y: at.y +. way *. (Rings.apexBack +. Rings.depth /. 2.)}: spot)

/** A hold opens only colors: the ring of the well, or under All colors the
 * hexagons. */
let opens = (well: int, at: spot, context: context): menu => {
  let way = wayOf(at, context)
  let level = wellAt(context, well)->Option.flatMap(well => well.color) == None ? 0 : 1
  {
    well,
    origin: at,
    way,
    at,
    phase: context.picker == "P"
      ? Hexagons({groups: [{at, level, color: context.color(well)}], value: None})
      : Coloring({
          ring: {
            apex: centerOf(at, way),
            dir: {x: 0., y: -.way},
            param: H,
            base: context.color(well),
            reach: Math.Constants.pi,
          },
          value: None,
          crossed: false,
        }),
  }
}

/** The tools of a well, around the hexagon where the pen touched it. */
let opensTools = (well: int, at: spot, context: context): menu => {
  well,
  origin: at,
  way: wayOf(at, context),
  at,
  phase: Tools({form: toolsAround(at, ~wet=context.wet, ~hand=context.hand), on: None}),
}

/** The choices that show around the pen, if the tools are open. */
let toolsOf = (menu: menu) =>
  switch menu.phase {
  | Tools({form}) => Some(form)
  | _ => None
  }

/** Line starts from the brush of the well, or from the pen's. */
let lining = (menu: menu, p: spot, context: context) => {
  let (width, opacity) = switch wellAt(context, menu.well) {
  | Some({width} as well) => (width, opacityOf(well))
  | _ => (context.pen.width, context.pen.opacity)
  }
  Lining({at: p, base: width, alpha: opacity, width, opacity})
}

let moves = (menu: menu, p: spot, context: context): menu => {
  let phase = switch menu.phase {
  | Coloring({ring, crossed}) => {
      let (next, value) = Rings.rings(ring, p, ~gaps=context.gaps)
      let crossed = crossed || next.apex != ring.apex
      let keeps = !crossed && Rings.dist(p, menu.origin) < Rings.keep
      Coloring({ring: next, value: keeps ? None : Some(value), crossed})
    }
  | Hexagons({groups}) => {
      let (groups, color) = Rings.compass(groups, p)
      let first = groups->Array.getUnsafe(0)
      let kept =
        groups->Array.length == 1 &&
          switch Around.at(colorsAround(first), p) {
          | Some((Center, _)) => true
          | _ => false
          }
      Hexagons({groups, value: kept ? None : Some(color)})
    }
  | Tools({form}) =>
    switch Around.at(form, p) {
    | Some((Item(Line), _)) => lining(menu, p, context)
    | Some((Item(Drop), at)) => Tools({form: formOf(at, dropChoices, ~hand=context.hand), on: None})
    | Some((Item(on), _)) => Tools({form, on: Some(on)})
    | _ => Tools({form, on: None})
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
  }
  {...menu, at: p, phase}
}

// The machine.

/** `t` is the time of the event in ms, where the host gives it. */
type pointer = {id: int, kind: Gesture.kind, x: float, y: float, t?: float}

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
  /** The pen tapped a well and lifted at `t`. `filled` says the tap put the
   * pen's color in an empty well. */
  | Tapped({well: int, t: float, filled: bool})
  | Pressing({id: int, kind: Gesture.kind, cell: cell, start: spot})
  | Carrying({id: int, last: spot})
  | Repeating({id: int, tool: tool})
  | Open({id: int, menu: menu})
  /** The pointer left its cell: it does nothing until it lifts. */
  | Spent({id: int})
  /** The hexagons of the palettes around `center`, where the pointer touched
   * the Picker cell. `id` is the pointer down on the cell or on a hexagon,
   * and `on` the palette under it. */
  | Picking({id: option<int>, center: spot, on: option<string>})
  /** The pen paints on the board, and was last at `last`. */
  | Painting({id: int, last: spot})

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
  /** The picker becomes this palette. */
  | Picks(string)
  /** The tray moves by this much, in pixels. */
  | Carries(float, float)
  /** A tap on the board, by the pen or a finger. */
  | Dabs(spot, Gesture.kind)
  /** The pen starts a stroke on the board. */
  | Begins(spot)
  /** The stroke on the board goes from one point to the next. */
  | Smears(spot, spot)
  /** The pen lifts from a stroke on the board. */
  | Lifts(spot)

let spotOf = (pointer: pointer): spot => {x: pointer.x, y: pointer.y}

let lifts = (menu: menu) =>
  switch menu.phase {
  | Coloring({value: Some(color)}) | Hexagons({value: Some(color)}) => [Colors(menu.well, color)]
  // A lift near the touch is a tap.
  | Coloring(_) => [Takes(menu.well)]
  | Hexagons(_) => Rings.dist(menu.at, menu.origin) < Rings.keep ? [Takes(menu.well)] : []
  | Tools({on: Some(Clear)}) => [Clears(menu.well)]
  | Tools({on: Some(Opt(opt))}) => [Options(menu.well, opt)]
  | Tools(_) => []
  | Lining({width, opacity}) => [Brushes(menu.well, width, opacity)]
  }

let step = (state: state, event: event, context: context): (state, array<action>) =>
  switch (state, event) {
  // A double tap on an empty well opens its tools with the well empty again.
  | (Tapped({well, t, filled}), Down({kind: Pen, t: now} as pointer, Well(index)))
    if index == well && now -. t <= twice && !context.fixed(index) => (
      Open({
        id: pointer.id,
        menu: opensTools(
          index,
          middleOf(~column=mod(index, cols), ~row=index / cols, ~place=context.place, ~hand=context.hand),
          context,
        ),
      }),
      filled ? [Clears(index)] : [],
    )
  | (Idle | Tapped(_), Down(pointer, Tool(Picker))) => (
      Picking({id: Some(pointer.id), center: spotOf(pointer), on: None}),
      [],
    )
  | (Picking({id: None, center}), Down(pointer, Palette(picker))) => (
      Picking({id: Some(pointer.id), center, on: Some(picker)}),
      [],
    )
  | (Picking({id: None}), Down(pointer, Tool(Picker))) => (Spent({id: pointer.id}), [])
  | (Idle | Tapped(_) | Picking({id: None}), Down(pointer, cell)) => (
      Pressing({id: pointer.id, kind: pointer.kind, cell, start: spotOf(pointer)}),
      [],
    )
  | (Picking({id: Some(id), center}), Move(pointer)) if pointer.id == id => (
      Picking({
        id: Some(id),
        center,
        on: palettesAround(center, ~hand=context.hand)
        ->Around.itemAt(spotOf(pointer))
        ->Option.map(palette => palette.picker),
      }),
      [],
    )
  | (Picking({id: Some(id), center, on}), Up(pointer)) if pointer.id == id =>
    switch on {
    | Some(picker) => (Idle, [Picks(picker)])
    | None => (Picking({id: None, center, on: None}), [])
    }
  | (Pressing({id, kind, cell, start}), Move(pointer)) if pointer.id == id =>
    if Rings.dist(spotOf(pointer), start) <= slop {
      (state, [])
    } else if kind == Touch || cell == Grip {
      (Carrying({id, last: spotOf(pointer)}), [Carries(pointer.x -. start.x, pointer.y -. start.y)])
    } else if cell == Board {
      (Painting({id, last: spotOf(pointer)}), [Begins(start), Smears(start, spotOf(pointer))])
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
  | (Painting({id, last}), Move(pointer)) if pointer.id == id => (
      Painting({id, last: spotOf(pointer)}),
      [Smears(last, spotOf(pointer))],
    )
  | (Painting({id, last}), Up(pointer)) if pointer.id == id => {
      let p = spotOf(pointer)
      (Idle, p == last ? [Lifts(p)] : [Smears(last, p), Lifts(p)])
    }
  | (Open({id, menu}), Move(pointer)) if pointer.id == id => (
      Open({id, menu: moves(menu, spotOf(pointer), context)}),
      [],
    )
  | (Open({id, menu}), Up(pointer)) if pointer.id == id => (Idle, lifts(menu))
  | (Pressing({id, kind, cell, start}), Up(pointer)) if pointer.id == id => (
      switch (cell, kind, pointer.t) {
      | (Well(well), Pen, Some(t)) =>
        Tapped({well, t, filled: wellAt(context, well) == None && !context.fixed(well)})
      | _ => Idle
      },
      switch cell {
      | Well(index) => [Takes(index)]
      | Tool(tool) => [Acts(tool)]
      | Extra(extra) => [Flips(extra)]
      | Board => [Dabs(start, kind)]
      | Grip | Palette(_) => []
      },
    )
  | (Carrying({id}) | Repeating({id}) | Spent({id}), Up(pointer)) if pointer.id == id => (Idle, [])
  | (
      Pressing({id})
      | Carrying({id})
      | Repeating({id})
      | Open({id})
      | Spent({id})
      | Picking({id: Some(id)})
      | Painting({id}),
      Cancel(pointer),
    ) if pointer.id == id => (Idle, [])
  | _ => (state, [])
  }

/** The open ring, hexagons or tools, if one is. */
let menuOf = (state: state) =>
  switch state {
  | Open({menu}) => Some(menu)
  | _ => None
  }

/** Where the selected color shows under R: the center of the ring. None
 * when no color is selected, or under P, which has no ring. */
let swatch = (menu: menu): option<spot> =>
  switch menu.phase {
  | Coloring({ring, value: Some(_)}) => Some(ring.apex)
  | _ => None
  }

/** The hexagons of the palettes, if they are open. */
let palettesOf = (state: state, ~hand) =>
  switch state {
  | Picking({center}) => Some(palettesAround(center, ~hand))
  | _ => None
  }

/** The palette under the pointer, while the hexagons are open. */
let paletteOn = (state: state) =>
  switch state {
  | Picking({on}) => on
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
