// The tray: the pen's palette, as a pure state machine. Sixteen wells in two
// rows and one row of tools float over the page. Under the Board, a board of
// paint sits above the wells. A well holds a color, a brush, or the two, and
// it can hold options. A tap gives the pen what the well holds. A second
// touch of the pen on the same well, soon after the tap, opens the tools of
// the well: hexagons glued around the pen make its line wider or thinner,
// raise or lower its opacity, turn its pressure on or off, or clear it. A
// hold opens only colors: the ring of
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

/** An option of the drop that a well can hold. */
type opt = Keep | Clean | Refill

/** The value that a move gives the well's brush, and which way. */
type change = Wider | Thinner | More | Less

/** A hexagon of the tools of a well. Settings opens the pressure and the
 * drop around it, and Drop opens the options of the drop. */
type choice = Change(change) | Pressure | Settings | Clear | Drop | Opt(opt)

type size = {width: float, height: float}

let text = "text"

let side = 36.
let cols = 8
let rows = 2
let grip = 18.

/** A finger tap shows the tray this high above the finger: three rows. */
let lifted = 3. *. side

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

/** The tools of a well, in their order. With wet paper, settings holds the
 * pressure and the drop. */
let choices = (~wet) => [
  Change(Wider),
  Change(More),
  wet ? Settings : Pressure,
  Change(Thinner),
  Change(Less),
  Clear,
]

let settingsChoices = [Pressure, Drop]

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
  | Change(Wider) => "wider"
  | Change(Thinner) => "thinner"
  | Change(More) => "more"
  | Change(Less) => "less"
  | Pressure => "pressure on"
  | Settings => "dots"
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

type picture = Dot | Square(string) | Diagonal(string) | Horizontal

let picture = (well: option<well>) =>
  switch well {
  | Some({color, width: _}) => Diagonal(color)
  | Some({width: _}) => Horizontal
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

type line = {change: change, at: spot, pen: spot, base: float, alpha: float, width: float, opacity: float}

type phase =
  /** The ring of hue, lightness or strength. `value` is the color the pen
   * reached, or none before the pen moves. `away` says the pen went farther
   * than the slop from the touch: until then, a lift is a tap. */
  | Coloring({ring: Rings.ring, value: option<Color.t>, away: bool})
  /** All colors: the groups of hexagons that the pen opened, the last one
   * around the hexagon it reached. `value` is the color the pen reached, or
   * none while it is in the first hexagon. */
  | Hexagons({groups: array<Rings.group>, value: option<Color.t>})
  /** The tools of a well around the hexagon where the pen touched it, the
   * pressure and the drop around settings, or the options of the drop around
   * the drop. `on` is the choice under the pen. */
  | Tools({form: Around.t<choice>, on: option<choice>})
  /** Wider, thinner, more or less: the line shows at `at`, where the pen
   * entered its hexagon. The change holds until the lift. Up widens; up or
   * right raises the opacity, and a left hand mirrors right. */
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
  /** The look the tray shows: the pen's, or the look of the selected strokes
   * when they share one. */
  pen: pen,
  /** Strokes are selected: a change of width or opacity starts from `pen`,
   * not from the well's brush. */
  selected: bool,
  /** The width of the eraser. */
  eraser: float,
  color: int => Color.t,
  fixed: int => bool,
}

let wellAt = (context: context, index) => context.wells[index]->Option.flatMap(well => well)

/** A direction of the six hexagons from the top, for the hand that writes:
 * a left hand mirrors it. */
let mirrored = (direction, ~hand) => hand == "left" ? mod(6 - direction, 6) : direction

/** The direction of a choice around the pen for a right hand. Wider sits
 * above thinner, and more faces less. The pressure and the drop open past
 * settings, and the options of the drop past the drop, away from the side the
 * pen came from. */
let directionOf = (choice: choice) =>
  switch choice {
  | Change(Wider) => 0
  | Change(More) => 1
  | Pressure | Settings | Opt(Keep) => 2
  | Change(Thinner) | Drop | Opt(Clean) => 3
  | Change(Less) | Opt(Refill) => 4
  | Clear => 5
  }

let formOf = (center: spot, choices, ~hand): Around.t<choice> => {
  center,
  items: choices->Array.map(choice => (choice, mirrored(directionOf(choice), ~hand))),
}

/** The tools of a well around the pen. */
let toolsAround = (center: spot, ~wet, ~hand) => formOf(center, choices(~wet), ~hand)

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

/** The color where the ring of a well with no color of its own opens: a
 * middle green, so its band shows hues and not the white of a pale pen. */
let green: Color.t = {l: 0.65, c: 0.16, h: 145.}

/** A hold opens only colors: the ring of the well, or under All colors the
 * hexagons. */
let opens = (well: int, at: spot, context: context): menu => {
  let way = wayOf(at, context)
  let base = wellAt(context, well)->Option.flatMap(well => well.color)->Option.mapOr(green, _ => context.color(well))
  {
    well,
    origin: at,
    way,
    at,
    phase: context.picker == "P"
      ? Hexagons({groups: [{at, level: 0, color: context.color(well)}], value: None})
      : Coloring({
          ring: {
            apex: centerOf(at, way),
            dir: {x: 0., y: -.way},
            sense: 1.,
            param: H,
            base,
            reach: Math.Constants.pi,
          },
          value: None,
          away: false,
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

/** A change starts from the brush of the well, or from the pen's. With a
 * selection, it starts from the look the tray shows. */
let lining = (menu: menu, change, p: spot, context: context) => {
  let (width, opacity) = switch wellAt(context, menu.well) {
  | Some({width} as well) if !context.selected => (width, opacityOf(well))
  | _ => (context.pen.width, context.pen.opacity)
  }
  Lining({change, at: p, pen: p, base: width, alpha: opacity, width, opacity})
}

/** The opacity some steps away, in whole percents. */
let stepOpacity = (opacity, steps) =>
  Math.round(Rings.clamp(opacity +. Int.toFloat(steps) *. opacityBy, Rings.leastOpacity, 1.) *. 100.) /. 100.

let steps = (distance, size) => Math.trunc(distance /. size)->Float.toInt

/** Up widens the line, and down thins it. */
let widens = (line: line, p: spot) => {
  ...line,
  pen: p,
  width: stepWidth(line.base, steps(line.at.y -. p.y, widthStep)),
}

/** Where a line shows. */
type box = {x: float, y: float, w: float, h: float}

/** The widest line that shows, in pixels. */
let widestShown = 200.

/** The width of the line as it shows, in pixels: at the zoom of the page, as
 * the stroke will be drawn. */
let shownWidth = (line: line, ~zoom: float) => Math.min(line.width *. zoom, widestShown)

/** The gap between the pen and the box of its line. */
let lift = 24.


/** The box of a line sits above the pen, so the pen does not hide it. With
 * no room above, it sits on the side away from the hand. */
let lineBox = (line: line, ~window: size, ~hand, ~zoom) => {
  let shown = shownWidth(line, ~zoom)
  let w = Math.max(132., shown +. 60.)
  let h = Math.max(62., shown +. 44.)
  let pen = line.pen
  let above = pen.y -. lift -. h
  above >= 0.
    ? {x: Rings.clamp(pen.x -. w /. 2., 0., window.width -. w), y: above, w, h}
    : {
        x: hand == "left" ? pen.x +. lift : pen.x -. lift -. w,
        y: Rings.clamp(pen.y -. h /. 2., 0., window.height -. h),
        w,
        h,
      }
}

let moves = (menu: menu, p: spot, context: context): menu => {
  let phase = switch menu.phase {
  | Coloring({ring, away}) => {
      let (next, value) = Rings.rings(ring, p, ~gaps=context.gaps)
      Coloring({ring: next, value: Some(value), away: away || Rings.dist(p, menu.origin) > slop})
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
    | Some((Item(Change(change)), _)) => lining(menu, change, p, context)
    | Some((Item(Settings), at)) => Tools({form: formOf(at, settingsChoices, ~hand=context.hand), on: None})
    | Some((Item(Drop), at)) => Tools({form: formOf(at, dropChoices, ~hand=context.hand), on: None})
    | Some((Item(on), _)) => Tools({form, on: Some(on)})
    | _ => Tools({form, on: None})
    }
  | Lining({change, at, alpha} as line) => {
      let up = at.y -. p.y
      let right = (p.x -. at.x) *. (context.hand == "left" ? -1. : 1.)
      Lining(
        switch change {
        | Wider | Thinner => widens(line, p)
        | More | Less => {...line, pen: p, opacity: stepOpacity(alpha, steps(up +. right, opacityStep))}
        },
      )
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
  /** The pen holds the eraser: the line of its width shows where it
   * touched. */
  | Sizing({id: int, line: line})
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
  /** The second touch of a double tap: what the tap gave the selected
   * strokes goes back. */
  | Untaps(int)
  /** The eraser takes this width and is chosen. */
  | Erases(float)
  | Clears(int)
  /** The option of the drop goes on the well and on the pen, or off the well
   * that has it. */
  | Options(int, opt)
  /** The well and the pen take this pressure. */
  | Pressures(int, bool)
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

/** Pressure flips the well's pressure, or the pen's when the well has none. */
let lifts = (menu: menu, context: context) =>
  switch menu.phase {
  | Coloring({value: Some(color), away: true}) | Hexagons({value: Some(color)}) => [Colors(menu.well, color)]
  // A lift that stayed near the touch is a tap.
  | Coloring(_) => [Takes(menu.well)]
  | Hexagons(_) => Rings.dist(menu.at, menu.origin) < Rings.keep ? [Takes(menu.well)] : []
  | Tools({on: Some(Clear)}) => [Clears(menu.well)]
  | Tools({on: Some(Opt(opt))}) => [Options(menu.well, opt)]
  | Tools({on: Some(Pressure)}) => [
      Pressures(
        menu.well,
        !(wellAt(context, menu.well)->Option.flatMap(well => well.pressure)->Option.getOr(context.pen.pressure)),
      ),
    ]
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
      filled ? [Clears(index)] : [Untaps(index)],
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
  | (Pressing({id, kind, cell, start}), Held(held)) if held == id =>
    switch cell {
    | Well(index) if !context.fixed(index) => (Open({id, menu: opens(index, start, context)}), [])
    | Tool(Eraser) if kind == Pen => {
        let width = context.eraser
        (Sizing({id, line: {change: Wider, at: start, pen: start, base: width, alpha: 1., width, opacity: 1.}}), [])
      }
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
  | (Open({id, menu}), Up(pointer)) if pointer.id == id => (Idle, lifts(menu, context))
  | (Sizing({id, line}), Move(pointer)) if pointer.id == id => (
      Sizing({id, line: widens(line, spotOf(pointer))}),
      [],
    )
  | (Sizing({id, line}), Up(pointer)) if pointer.id == id => (Idle, [Erases(line.width)])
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
      | Sizing({id})
      | Spent({id})
      | Picking({id: Some(id)})
      | Painting({id}),
      Cancel(pointer),
    ) if pointer.id == id => (Idle, [])
  | _ => (state, [])
  }

/** The line of a width, if one shows: a change of a well, or the eraser. */
let lineOf = (state: state) =>
  switch state {
  | Open({menu: {phase: Lining(line)}}) | Sizing({line}) => Some(line)
  | _ => None
  }

/** What the lift gives a well while the pen moves: a color, or a width and
 * an opacity. */
type reach = Tint(Color.t) | Width(float, float)

/** What the lift would give now, if the pen moved on a ring, on the
 * hexagons or on a change. */
let reached = (state: state) =>
  switch state {
  | Open({menu: {phase: Coloring({value: Some(color), away: true}) | Hexagons({value: Some(color)})}}) =>
    Some(Tint(color))
  | Open({menu: {phase: Lining({width, opacity})}}) => Some(Width(width, opacity))
  | _ => None
  }

/** The open ring, hexagons or tools, if one is. */
let menuOf = (state: state) =>
  switch state {
  | Open({menu}) => Some(menu)
  | _ => None
  }

/** Where the selected color shows under R, and the color: the center of the
 * ring shows the color the pen reached, or the well's before the pen moves.
 * None under P, which has no ring. */
let swatch = (menu: menu): option<(spot, Color.t)> =>
  switch menu.phase {
  | Coloring({ring, value}) => Some((ring.apex, value->Option.getOr(ring.base)))
  | _ => None
  }

/** What a well shows: while the pen moves on its ring, the color the pen
 * reached. The well takes that color only at the lift. With a selection,
 * the selected strokes show it, and the well keeps its own. */
let shownWell = (state: state, index, well: option<well>, ~selected=false) =>
  switch state {
  | Open({menu: {well: ringed, phase: Coloring({value: Some(color)})}}) if ringed == index && !selected =>
    Some({...well->Option.getOr({}), color: Color.hex(color)})
  | _ => well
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
