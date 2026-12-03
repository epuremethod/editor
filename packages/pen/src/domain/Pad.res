open Tilia

// The pad: my strokes, the selection, the view, the tray and the settings.
// Pointer events go through the gestures, and their actions change the pad.
// The host gives the settings it saved as JSON and hears each change of them,
// and it gives the theme: the pad keeps no storage, and a reload starts a
// blank page.

/** A stroke keeps its pen points only so a host can read them (`raw`), and
 * so selection and the eraser have points to test: a stroke read from a file
 * has points along its curves. `line` is what the pen drew, fitted once: a
 * stroke with no line, as a host may give one, is fitted once when it is
 * first drawn. Only a paint area has `area`: its cuts. */
type stroke = {
  id: string,
  raw: array<Ink.point>,
  order?: int,
  ink?: Ink.ink,
  brush?: Brush.t,
  width?: float,
  /** The width follows the pressure of the points. */
  pressure?: bool,
  line?: Ink.line,
  area?: array<Ink.cut>,
}

/** What one finger does after the tap zone. */
type hand = Lifted | Moving | Sizing | Undecided | Circling | Scrolling

type size = {width: float, height: float}

/** The frame of a picture of a rectangle of the pad: its corner in pad
 * units, the pixels for one pad unit, and its size in pixels. */
type shot = {x: float, y: float, k: float, w: int, h: int}

let shot = (~x, ~y, ~width, ~height, ~scale): option<shot> =>
  width > 0. && height > 0. && scale > 0.
    ? Some({
        x,
        y,
        k: scale,
        w: Math.ceil(width *. scale)->Float.toInt,
        h: Math.ceil(height *. scale)->Float.toInt,
      })
    : None

type t = {
  mutable strokes: array<stroke>,
  /** The stroke the pen draws now. Its `line` holds the frozen curves. */
  mutable live: option<stroke>,
  /** The raw point where the unfrozen tail of the live stroke starts. */
  mutable tail: int,
  /** The pen points of the live stroke: tilia does not track the points, so
   * a view that draws them watches this count. */
  mutable points: int,
  /** The ids of the selected strokes: one ink group. */
  mutable selection: array<string>,
  /** The box around the selected strokes, before a move or a resize. */
  selectionBox: option<Ink.bounds>,
  /** The color, the width and the opacity that every selected stroke has,
   * or none when they differ. */
  selectionLook: option<Tray.pen>,
  /** The pane's size in CSS pixels, as the view gives it. */
  mutable pane: size,
  /** The top left corner of the pane in the window, as the view gives it. */
  mutable paneAt: Ink.place,
  /** The middle of the delete cross on the screen, while a selection shows. */
  crossAt: option<Gesture.spot>,
  mutable view: Gesture.view,
  /** The sixteen wells of the tray. A change replaces one well, so a view
   * of a well hears only its own. */
  wells: array<option<Tray.well>>,
  /** The place of the tray in the window: none until a drag puts it, and
   * the tray then is at `home`. */
  mutable trayAt: option<Ink.place>,
  /** The first place of the tray, as the view gives it. */
  mutable home: Ink.place,
  /** A finger tap on the page hid the tray. A reload shows it. */
  mutable trayHidden: bool,
  /** The board of paint, under the Board. A host that loads other settings
   * replaces it whole. */
  mutable board: Board.t,
  /** The paint changes in place: a view of the board watches this count. */
  mutable painted: int,
  /** The pointer on the tray, and the ring of a well when one is open. */
  mutable tray: Tray.state,
  /** The row that Settings opens shows. */
  mutable panel: bool,
  /** The window's size in CSS pixels, as the view gives it. */
  mutable window: Tray.size,
  /** The host allows wet paper: the tray then has its water and its drop. */
  wet: bool,
  mutable settings: Ink.settings,
  /** "light" or "dark", as the host gives it. */
  mutable theme: string,
  /** The shader effects the host asks for: none draws the ink alone. */
  mutable effect: array<Effect.pass>,
  /** Four numbers of the host's, for its own use: every hook of the effect
   * reads them as `u_host`. They are 0 until the host sets them. A new value
   * draws a new frame, and compiles no program again. */
  mutable host: (float, float, float, float),
  /** What the host lays under the ink, if anything. Set it with `lays`. */
  mutable backdrop: option<Backdrop.t>,
  /** The ink glazes the page: it multiplies a light page and screens a dark
   * one, so a color over black print keeps the print black. */
  mutable glaze: bool,
  /** The colors the page gives, read by the view. */
  mutable tokens: Ink.tokens,
  /** There is something to undo, or to redo. */
  mutable undoable: bool,
  mutable redoable: bool,
  /** The eraser is touching, at this pad point. */
  mutable erasing: option<Ink.point>,
  mutable gesture: Gesture.state,
  mutable hand: hand,
  /** The finger's drag so far, in pad units, while it moves or resizes the
   * selection. */
  mutable moved: Gesture.spot,
  /** A drag from empty paper: the finger's loop, in pad units. The strokes
   * it circles are selected. */
  mutable scrub: array<Ink.point>,
  /** Where the finger is now: the loop keeps a point only every few pixels. */
  mutable scrubTip: option<Ink.point>,
  /** The view glides on after a quick scroll, at this speed in pad units
   * per ms. */
  mutable glide: option<float>,
  /** What the last pen contact did, for a debug view. */
  mutable outcome: string,
  /** Safari stopped every touch of the page: the pen's hover stopped five
   * times in a row with no contact. The next contact of the pen ends it. */
  mutable touchesFrozen: bool,
  /** The host chooses the theme: the Theme switch shows only then. */
  themeSwitch: bool,
  /** The pad takes a pointer event. */
  takes: Gesture.event => unit,
  /** The tray takes a pointer event. */
  trays: Tray.event => unit,
  /** The window has this size now: the tray stays inside it. */
  fits: Tray.size => unit,
  /** The glide runs for that many ms. */
  glides: float => unit,
  deletes: unit => unit,
  sets: Ink.settings => unit,
  /** The drawing a file held, or a blank page: it starts a new history. */
  loads: array<stroke> => unit,
  /** A blank page. */
  clears: unit => unit,
  /** Lays a backdrop under the ink, or takes it away. */
  lays: option<Backdrop.t> => unit,
  /** The mounted painter draws a shot and answers its PNG as base64. */
  mutable shoots: option<shot => option<string>>,
  /** A picture of a rectangle of the pad, given in pad units: the paper, the
   * backdrop and the ink as on screen, with no effect. `scale` is the pixels
   * for one pad unit. The answer is a PNG as base64 with no `data:` prefix,
   * or nothing when no painter is mounted, the rectangle is empty or the GPU
   * refuses the size. With no backdrop, the ink is on a transparent ground. */
  snapshot: (~x: float, ~y: float, ~width: float, ~height: float, ~scale: float) => promise<option<string>>,
}

/** Strokes this close, in pad units, are one ink group. lea reads it to
 * find the groups. */
let gap = 12.

/** The delete cross sits on a frame this far outside the selection's box,
 * and its middle stays this far inside the pane, in CSS pixels. */
let crossGap = 24.
let crossInset = 24.

/** The frame stands this far outside the selection's box, in CSS pixels. */
let frameMargin = 8.

/** A touch this close to the frame's top left corner, in CSS pixels,
 * resizes the selection. */
let handleReach = 24.

/** A resize keeps at least this part of the selection's size. */
let smallest = 0.05

/** Pen points along a cut of the eraser, and the piece it leaves that goes
 * away. */
let cutStep = 1.5
let crumb = 2.

/** A glide starts above this speed, and stops below `slowest`, in CSS
 * pixels per ms. */
let fastest = 0.2
let slowest = 0.02

/** A glide loses speed by a factor of e in this many ms, as iOS does. */
let friction = 325.

let origin: Gesture.view = {x: 0., y: 0., zoom: 1.}

/** The defaults, with what was saved over them: an older pad may lack a
 * setting. */
let merged: (Ink.settings, Ink.settings) => Ink.settings = %raw(`(defaults, saved) => ({...defaults, ...saved})`)

external json: 'a => JSON.t = "%identity"
external cast: JSON.t => 'a = "%identity"

/** The settings a host saved, as JSON: a missing or wrong setting reads as
 * its default. */
let read = (saved: JSON.t): Ink.settings =>
  switch saved {
  | Object(_) =>
    let settings = merged(Ink.defaults, saved->cast)
    {
      ...settings,
      eraser: Ink.readEraser(json(settings.eraser)),
      tool: Ink.readTool(json(settings.tool)),
      color: Tray.isColor(settings.color) ? settings.color : Tray.text,
      picker: Tray.pickers->Array.includes(settings.picker) ? settings.picker : "R",
      drop: Tray.drops->Array.includes(settings.drop) ? settings.drop : "refill",
      paper: settings.paper == "wet" ? "wet" : "strokes",
    }
  | _ => Ink.defaults
  }

/** The wells and the place of the tray that a host saved with the
 * settings: a pad saved before the tray reads as the first tray. */
let readTray = (saved: option<JSON.t>): (array<option<Tray.well>>, option<Ink.place>) =>
  switch saved {
  | Some(Object(fields)) => (
      fields->Dict.get("wells")->Option.mapOr(Tray.first(), Tray.readWells),
      fields->Dict.get("tray")->Option.flatMap(Tray.readPlace),
    )
  | _ => (Tray.first(), None)
  }

/** Whether the tray was hidden when the host saved the settings. A pad with
 * no saved choice starts hidden: a host that loads its settings after the
 * first render then shows the tray once, with no blink. */
let readHidden = (saved: option<JSON.t>) =>
  switch saved {
  | Some(Object(fields)) => fields->Dict.get("trayHidden") != Some(Boolean(false))
  | _ => true
  }

/** The board of paint that a host saved with the settings: a pad saved
 * before the board reads as an empty board. */
let readBoard = (saved: option<JSON.t>): Board.t =>
  switch saved {
  | Some(Object(fields)) =>
    switch fields->Dict.get("board") {
    | Some(String(text)) => Board.decode(text)
    | _ => Board.make()
    }
  | _ => Board.make()
  }

let savingAll: (Ink.settings, array<option<Tray.well>>, option<Ink.place>, bool, option<string>) => JSON.t = %raw(`(settings, wells, tray, trayHidden, board) => ({...settings, wells: wells.map(well => (well ? {...well} : null)), tray: tray ? {...tray} : null, trayHidden, ...(board === undefined ? {} : {board})})`)

/** What the host saves: the settings, with the wells, the place of the
 * tray and whether it is hidden, and the paint of the board when it is
 * given. The eraser saves as the pen, as `read` reads it: a host that
 * compares what it saved with the pad then sees no change while the pen
 * erases. */
let saving = (settings: Ink.settings, wells, tray, ~hidden=false, ~board: option<Board.t>=?) =>
  savingAll(
    {...settings, tool: settings.tool == "eraser" ? "ink" : settings.tool},
    wells,
    tray,
    hidden,
    board->Option.map(Board.encode),
  )

let spotOf = (point: Ink.point): Gesture.spot => {x: point.x, y: point.y}

let brushOf = (stroke: stroke) => stroke.brush->Option.getOr(Brush.pen)

let widthOf = (stroke: stroke, settings: Ink.settings) => stroke.width->Option.getOr(settings.width)

/** A stroke's line: what was fitted when it was drawn, or a first fit of its
 * pen points. */
let lineOf = (stroke: stroke, settings: Ink.settings) =>
  switch stroke.line {
  | Some(line) => line
  | None => Brush.line(brushOf(stroke), stroke.raw, settings)
  }

let isArea = (stroke: stroke) => stroke.area != None

@val external freeze: 'a => 'a = "Object.freeze"

/** How the ink meets a backdrop with the glaze: the strokes are laid
 * together, then the whole ink multiplies a light page or screens a dark
 * one, once. None when the ink is drawn straight on the canvas. */
let glazes = (pad: t): option<Effect.blend> =>
  switch (pad.backdrop, pad.glaze, pad.theme) {
  | (Some(_), true, "dark") => Some(Screen)
  | (Some(_), true, _) => Some(Multiply)
  | _ => None
  }

/** A stroke is only ever replaced whole. The pad keeps its strokes in a
 * frozen array, so tilia tracks the array and gives the strokes back as they
 * are, with no proxy over their points. */
let stores = (pad: t, strokes: array<stroke>) => pad.strokes = freeze(strokes->Array.copy)

/** The live stroke is frozen for the same reason: the pen pushes its points
 * and its curves grow, and `points` tells of each new point. */
let living = (stroke: stroke) => freeze(stroke)

/** The point is inside the loop (ray casting): the loop closes from its
 * last point back to its first. */
let inside = (loop: array<Ink.point>, point: Ink.point) => {
  let count = loop->Array.length
  let within = ref(false)
  for index in 0 to count - 1 {
    let a = loop->Array.getUnsafe(index)
    let b = loop->Array.getUnsafe(index == 0 ? count - 1 : index - 1)
    if (
      a.y > point.y != (b.y > point.y) &&
        point.x < (b.x -. a.x) *. (point.y -. a.y) /. (b.y -. a.y) +. a.x
    ) {
      within := !within.contents
    }
  }
  within.contents
}

/** At most this many points of a stroke are tested against a loop. */
let tested = 16

/** A stroke is circled when at least half of its points are inside the
 * loop: its box must touch the loop's box, and a sample of its points is
 * tested, so a long stroke costs no more than a short one. */
let circled = (loop: array<Ink.point>, raw: array<Ink.point>, ~box=Ink.bounds(loop)) =>
  loop->Array.length >= 3 &&
  raw->Array.length > 0 &&
  Ink.near(box, Ink.bounds(raw), 0.) && {
      let count = raw->Array.length
      let sample =
        count <= tested
          ? raw
          : Array.fromInitializer(~length=tested, index => raw->Array.getUnsafe(index * (count - 1) / (tested - 1)))
      Int.toFloat(sample->Array.filter(point => inside(loop, point))->Array.length) >=
        Int.toFloat(sample->Array.length) /. 2.
    }

/** The box around the selected strokes, before a move or a resize. */
let selectionBoxOf = (pad: t) => {
  let selected = Set.fromArray(pad.selection)
  switch pad.strokes->Array.filter(stroke => selected->Set.has(stroke.id)) {
  | [] => None
  | selected => Some(selected->Array.flatMap(stroke => stroke.raw)->Ink.bounds)
  }
}

/** The shift of the selection under the finger. A resize keeps the bottom
 * right corner of the box in place and its proportions: the drag counts
 * along the box's diagonal. */
let shiftOf = (pad: t): Ink.shift =>
  switch (pad.hand, pad.selectionBox) {
  | (Moving, _) => {...Ink.noShift, offset: {x: pad.moved.x, y: pad.moved.y}}
  | (Sizing, Some(box)) => {
      let w = box.right -. box.left
      let h = box.bottom -. box.top
      let diagonal = w *. w +. h *. h
      let k =
        diagonal > 0.
          ? Math.max(smallest, 1. -. (pad.moved.x *. w +. pad.moved.y *. h) /. diagonal)
          : 1.
      {...Ink.noShift, anchor: {x: box.right, y: box.bottom}, k}
    }
  | _ => Ink.noShift
  }

/** The touch is on the handle at the top left corner of the selection's
 * frame. A touch inside the box moves the selection, so a small selection
 * still moves. */
let onHandle = (pad: t, at: Gesture.spot) =>
  switch pad.selectionBox {
  | Some(box) => {
      let zoom = pad.view.zoom
      let margin = frameMargin /. zoom
      let inside = at.x >= box.left && at.x <= box.right && at.y >= box.top && at.y <= box.bottom
      !inside && Math.hypot(at.x -. (box.left -. margin), at.y -. (box.top -. margin)) <= handleReach /. zoom
    }
  | None => false
  }

/** At a bottom corner of a frame around the selection's box: the right one
 * for a right hand, the left one for a left hand. Its middle stays inside
 * the pane. */
let crossOf = (pad: t) =>
  switch pad.selectionBox {
  | Some(box) => {
      let {view, pane} = pad
      let box = Ink.shiftedBox(box, shiftOf(pad))
      let x =
        pad.settings.hand == "left"
          ? (box.left -. view.x) *. view.zoom -. crossGap
          : (box.right -. view.x) *. view.zoom +. crossGap
      let y = (box.bottom -. view.y) *. view.zoom +. crossGap
      let within = (value, low, high) => Math.max(low, Math.min(value, high))
      Some({
        Gesture.x: within(x, crossInset, pane.width -. crossInset),
        y: within(y, crossInset, pane.height -. crossInset),
      })
    }
  | _ => None
  }

/** The strokes the loop circles, in their order. */
let circles = (pad: t) => {
  // A plain copy: through tilia's proxy, each read of a point is slow, and
  // the test reads the loop once for each sampled point of each stroke.
  let loop = pad.scrub->Array.map((point): Ink.point => {x: point.x, y: point.y, p: point.p})
  let box = Ink.bounds(loop)
  pad.strokes
  ->Array.filter(stroke => circled(loop, stroke.raw, ~box))
  ->Array.map(stroke => stroke.id)
}

/** The loop keeps a point only this far from the last one, in CSS pixels. */
let step = 4.

// The eraser.

/** The two segments come closer than `reach`, by their boxes. */
let segmentsNear = (p0: Ink.point, p1: Ink.point, a: Ink.point, b: Ink.point, reach) =>
  Math.max(Math.min(p0.x, p1.x) -. Math.max(a.x, b.x), Math.min(a.x, b.x) -. Math.max(p0.x, p1.x)) < reach &&
  Math.max(Math.min(p0.y, p1.y) -. Math.max(a.y, b.y), Math.min(a.y, b.y) -. Math.max(p0.y, p1.y)) < reach

let lengthOf = (points: array<Ink.point>) =>
  points->Array.reduceWithIndex(0., (sum, point, index) =>
    index == 0 ? sum : sum +. Ink.distance(points->Array.getUnsafe(index - 1), point)
  )

/** The eraser, from a to b at this width: a paint area remembers the cut, a
 * line keeps the pieces outside the band, each with its own curves. */
let cuts = (stroke: stroke, a: Ink.point, b: Ink.point, width: float, settings: Ink.settings, ~pieceId) =>
  switch stroke.area {
  | Some(area) =>
    let reach = width /. 2.
    if (
      inside(stroke.raw, a) || inside(stroke.raw, b) ||
      stroke.raw->Array.some(point => Ink.toSegment(point, a, b) < reach)
    ) {
      [{...stroke, area: [...area, {a, b, width}]}]
    } else {
      [stroke]
    }
  | None => {
      let reach = (width +. widthOf(stroke, settings)) /. 2.
      let near =
        stroke.raw->Array.someWithIndex((q, index) =>
          index > 0 && segmentsNear(stroke.raw->Array.getUnsafe(index - 1), q, a, b, reach)
        )
      if !near {
        [stroke]
      } else {
        let pieces = []
        let piece = ref([])
        let hit = ref(false)
        let flush = () => {
          if piece.contents->Array.length > 0 {
            pieces->Array.push(piece.contents)
          }
          piece := []
        }
        stroke.raw->Array.forEachWithIndex((q, index) =>
          if index == 0 {
            if Ink.toSegment(q, a, b) < reach {
              hit := true
            } else {
              piece.contents->Array.push(q)
            }
          } else {
            let from = stroke.raw->Array.getUnsafe(index - 1)
            let parts = Math.Int.max(1, Math.Int.ceil(Ink.distance(from, q) /. cutStep))
            for k in 1 to parts {
              let point = Ink.lerp(from, q, Int.toFloat(k) /. Int.toFloat(parts))
              if Ink.toSegment(point, a, b) < reach {
                hit := true
                flush()
              } else {
                piece.contents->Array.push(point)
              }
            }
          }
        )
        if !hit.contents {
          [stroke]
        } else {
          flush()
          pieces
          ->Array.filter(points => lengthOf(points) >= crumb)
          ->Array.map(points => {
            ...stroke,
            id: pieceId(),
            raw: points,
            line: Brush.line(brushOf(stroke), points, settings),
          })
        }
      }
    }
  }

let flipped = (value, a, b) => value == a ? b : a

/** The family and the palette of the Teacher colors. */
let teacher = (0, 1)

let teacherPalette = () => {
  let (family, palette) = teacher
  (Palette.families->Array.getUnsafe(family)).palettes->Array.getUnsafe(palette)
}

/** The colors of a palette as they show: its dark colors on a dark theme,
 * and the page's own color where the page gives one. */
let colorsOf = (palette: Palette.palette, pad: t) => {
  let colors = switch palette.dark {
  | Some(dark) if pad.theme == "dark" => dark
  | _ => palette.colors
  }
  colors->Array.mapWithIndex((color, place) =>
    switch Ink.tokenOf(palette.name, place, pad.tokens) {
    | "" => color
    | token => Color.ofHex(token)
    }
  )
}

/** The ink of a color as a well holds one, with no opacity. The text color
 * and a Teacher color follow the theme and the page. */
let inkOfColor = (color: string): Ink.ink =>
  switch Tray.teacherOf(color) {
  | Some(place) => {
      let palette = teacherPalette()
      let hexOf = colors => colors[place]->Option.mapOr(Ink.accent, Color.hex)
      Cell({
        palette: palette.name,
        place,
        light: hexOf(palette.colors),
        dark: hexOf(palette.dark->Option.getOr(palette.colors)),
      })
    }
  | None => color == Tray.text ? Ink.textInk : Plain(color)
  }

/** The color of the pen's ink, with no opacity. */
let inkOf = (pad: t): Ink.ink => inkOfColor(pad.settings.color)

/** What a new stroke is drawn with. */
let inkNow = (pad: t): Ink.ink => inkOf(pad)->Ink.faded(pad.settings.opacity)

let brushNow = (_pad: t) => Brush.pen

/** A stroke with a color as a well holds one, a brush (a width and an
 * opacity), or both. Under a new color it keeps its own opacity, and under a
 * new brush its own color. A paint area takes only the color. The stroke is
 * the same when nothing changes. */
let restyled = (pad: t, stroke: stroke, ~color: option<string>, ~brush: option<(float, float)>) => {
  let brush = isArea(stroke) ? None : brush
  let opacity = switch brush {
  | Some((_, opacity)) => opacity
  | None => stroke.ink->Option.mapOr(1., ink => Ink.alphaOf(ink, ~theme=pad.theme))
  }
  let ink = switch color->Option.map(inkOfColor)->Option.orElse(stroke.ink) {
  | None if opacity == 1. => None
  | ink => Some(ink->Option.getOr(Ink.textInk)->Ink.withOpacity(opacity))
  }
  let width = brush->Option.mapOr(stroke.width, ((width, _)) => Some(width))
  ink == stroke.ink && width == stroke.width ? stroke : {...stroke, ?ink, ?width}
}

/** The color of a stroke as a well holds one. */
let wellColorOf = (pad: t, stroke: stroke) =>
  switch stroke.ink {
  | None | Some(Lane({lane: 0})) => Tray.text
  | Some(Cell({palette: "Teacher", place})) => Tray.teacher(place)
  | Some(ink) => `${Ink.opaque(Ink.shown(ink, ~theme=pad.theme))}ff`
  }

/** The look of a stroke as the tray shows it. The opacity is in whole
 * percents, as the tray steps it: the ink keeps it in one byte. */
let lookOf = (pad: t, stroke: stroke): Tray.pen => {
  color: wellColorOf(pad, stroke),
  width: widthOf(stroke, pad.settings),
  opacity: Math.round(stroke.ink->Option.mapOr(1., ink => Ink.alphaOf(ink, ~theme=pad.theme)) *. 100.) /. 100.,
  pressure: pad.settings.pressure,
}

let selectionLookOf = (pad: t) => {
  let selected = Set.fromArray(pad.selection)
  switch pad.strokes->Array.filter(stroke => selected->Set.has(stroke.id))->Array.map(stroke => lookOf(pad, stroke)) {
  | [] => None
  | looks => {
      let first = looks->Array.getUnsafe(0)
      looks->Array.every(look => look == first) ? Some(first) : None
    }
  }
}

let selects = (pad: t) => pad.selection->Array.length > 0

/** A color of the tray as it shows, as "#rrggbbaa". */
let shownColor = (pad: t, color: string) =>
  switch Tray.teacherOf(color) {
  | Some(place) => colorsOf(teacherPalette(), pad)[place]->Option.mapOr(Ink.accent, Color.hex)
  | None =>
    if color == Tray.text {
      let (light, dark) = Ink.text
      pad.tokens.main == "" ? pad.theme == "dark" ? dark : light : pad.tokens.main
    } else {
      color
    }
  }

/** The pen's color as a well holds one. */
let penColor = (pad: t) => pad.settings.color

let sameColor = (pad: t, a: string, b: string) =>
  Ink.opaque(shownColor(pad, a)) == Ink.opaque(shownColor(pad, b))

/** The pen's own color, width, opacity and pressure. */
let ownPen = (pad: t): Tray.pen => {
  color: penColor(pad),
  width: pad.settings.width,
  opacity: pad.settings.opacity,
  pressure: pad.settings.pressure,
}

/** The look the tray shows: the look of the selected strokes when they
 * share one, or the pen's. */
let trayPen = (pad: t): Tray.pen => pad.selectionLook->Option.getOr(ownPen(pad))

/** Under the Teacher picker, the first row shows the fixed Teacher colors
 * in place of its wells. */
let fixed = (pad: t, index: int) => pad.settings.picker == "T" && index < Tray.cols

let wellOf = (pad: t, index: int) => pad.wells[index]->Option.flatMap(well => well)

/** The pen has all that the well holds. */
let hasWell = (pad: t, index: int) =>
  pad.settings.tool != "eraser" &&
  wellOf(pad, index)->Option.mapOr(false, well =>
    Tray.has(well, trayPen(pad), ~same=(a, b) => sameColor(pad, a, b))
  )

/** The well shows its outline. */
let marks = (pad: t, index: int) =>
  fixed(pad, index)
    ? pad.settings.tool != "eraser" && pad.settings.color == Tray.teacher(index)
    : hasWell(pad, index)

/** The board of paint is part of the tray while the picker is the Board. */
let boardOn = (pad: t) => pad.settings.picker == "B"

let boardShows = (pad: t) => boardOn(pad) && !pad.trayHidden

/** The place of the tray that a finger tap at this pad point shows: three
 * rows above the finger, with the first marked well over it, or the middle of the
 * wells when no well is marked. */
let shownAt = (pad: t, spot: Gesture.spot): Ink.place => {
  let finger: Gesture.spot = {
    x: pad.paneAt.x +. (spot.x -. pad.view.x) *. pad.view.zoom,
    y: pad.paneAt.y +. (spot.y -. pad.view.y) *. pad.view.zoom,
  }
  let hand = pad.settings.hand
  let marked = Array.fromInitializer(~length=Tray.wells, index => index)->Array.find(index => marks(pad, index))
  let over = switch marked {
  | Some(index) => Tray.middleOf(~column=mod(index, Tray.cols), ~row=0, ~place={x: 0., y: 0.}, ~hand).x
  | None => (hand == "left" ? Tray.grip : 0.) +. Tray.side *. Int.toFloat(Tray.cols) /. 2.
  }
  let {height} = Tray.size(~panel=pad.panel)
  let inside = Tray.placed(
    {x: finger.x -. over, y: finger.y -. height -. Tray.lifted},
    ~window=pad.window,
    ~panel=pad.panel,
    ~board=boardOn(pad),
  )
  {x: inside.x, y: inside.y}
}

/** Where the tray is in the window: the top left corner of its wells. */
let trayPlace = (pad: t): Ink.place => {
  let at = pad.trayAt->Option.getOr(pad.home)
  let inside = Tray.placed({x: at.x, y: at.y}, ~window=pad.window, ~panel=pad.panel, ~board=boardOn(pad))
  {x: inside.x, y: inside.y}
}

/** A point of the window as a point of the board. */
let onBoard = (pad: t, at: Gesture.spot): Gesture.spot => {
  let {x, y} = trayPlace(pad)
  let corner = Tray.boardAt(~place={x, y}, ~hand=pad.settings.hand)
  {x: at.x -. corner.x, y: at.y -. corner.y}
}

let trayContext = (pad: t): Tray.context => {
  hand: pad.settings.hand,
  place: {
    let {x, y} = trayPlace(pad)
    {x, y}
  },
  picker: pad.settings.picker,
  gaps: pad.settings.gaps,
  wet: pad.wet,
  window: pad.window,
  wells: pad.wells,
  pen: trayPen(pad),
  selected: selects(pad),
  eraser: pad.settings.eraser,
  color: index =>
    Color.ofHex(
      shownColor(pad, wellOf(pad, index)->Option.flatMap(well => well.color)->Option.getOr(trayPen(pad).color)),
    ),
  fixed: index => fixed(pad, index),
}

/** The picture the mounted painter draws of a rectangle of the pad. */
let shoot = (pad: t, ~x, ~y, ~width, ~height, ~scale) =>
  switch (pad.shoots, shot(~x, ~y, ~width, ~height, ~scale)) {
  | (Some(shoots), Some(shot)) => shoots(shot)
  | _ => None
  }

let make = (
  ~settings: option<JSON.t>=?,
  ~onSettings: JSON.t => unit=_ => (),
  ~onTheme: option<string => unit>=?,
  ~onTap: option<Gesture.spot => bool>=?,
  ~wet: bool=false,
): t => {
  let (wells, trayAt) = readTray(settings)
  let board = readBoard(settings)
  // The paint the brush holds along a stroke on the board, or none while
  // the eraser rubs.
  let brush: ref<option<Color.t>> = ref(None)
  // A stroke read from a file takes its order number as its id: an id made
  // here never equals one.
  let count = ref(0)
  let fresh = () => {
    count := count.contents + 1
    `s${count.contents->Int.toString}`
  }
  // Order numbers leave room between two strokes for the pieces a cut leaves,
  // so a piece stays below the strokes drawn after its stroke.
  let spacing = 16
  let orders = ref(0)
  let nextOrder = () => {
    orders := orders.contents + spacing
    orders.contents
  }
  let past: ref<array<array<stroke>>> = ref([])
  let future: ref<array<array<stroke>>> = ref([])
  let freezer = ref(Ink.freezer())
  let watch = ref(Freeze.start)
  let watches = (pad: t, next: Freeze.t) => {
    watch := next
    let frozen = Freeze.frozen(next)
    if pad.touchesFrozen != frozen {
      pad.touchesFrozen = frozen
    }
  }
  // What the eraser cut, since it touched: the strokes before it, to undo.
  let erased: ref<option<array<stroke>>> = ref(None)
  // While the pen moves on the tray with a selection, the selected strokes
  // show what the lift would give: the strokes before it, and what they show.
  let pending: ref<option<array<stroke>>> = ref(None)
  let showing: ref<option<Tray.reach>> = ref(None)
  // The strokes before a tap gave its well to the selection.
  let tapped: ref<option<array<stroke>>> = ref(None)
  let tells = (pad: t) =>
    onSettings(saving(pad.settings, pad.wells, pad.trayAt, ~hidden=pad.trayHidden, ~board=pad.board))
  let keepsHistory = (pad: t) => {
    pad.undoable = past.contents->Array.length > 0
    pad.redoable = future.contents->Array.length > 0
  }
  let remembers = (pad: t, before: array<stroke>) => {
    past := [...past.contents, before]
    if past.contents->Array.length > 200 {
      past := past.contents->Array.slice(~start=1)
    }
    future := []
    keepsHistory(pad)
  }
  let undo = (pad: t) =>
    switch past.contents->Array.at(-1) {
    | None => ()
    | Some(before) => {
        future := [...future.contents, pad.strokes]
        past := past.contents->Array.slice(~start=0, ~end=past.contents->Array.length - 1)
        stores(pad, before)
        pad.selection = []
        keepsHistory(pad)
      }
    }
  let redo = (pad: t) =>
    switch future.contents->Array.at(-1) {
    | None => ()
    | Some(after) => {
        past := [...past.contents, pad.strokes]
        future := future.contents->Array.slice(~start=0, ~end=future.contents->Array.length - 1)
        stores(pad, after)
        pad.selection = []
        keepsHistory(pad)
      }
    }
  let setting = (pad: t, settings: Ink.settings) => {
    pad.settings = settings
    tells(pad)
  }
  let erases = (pad: t, a: Ink.point, b: Ink.point) => {
    let pieceId = () => fresh()
    stores(pad, pad.strokes->Array.flatMap(stroke => cuts(stroke, a, b, pad.settings.eraser, pad.settings, ~pieceId)))
  }
  let applies = (pad: t, action: Gesture.action) =>
    switch action {
    | Starts(point) if pad.settings.tool == "eraser" => {
        pad.erasing = Some(point)
        erased := Some(pad.strokes)
        erases(pad, point, point)
      }
    | Starts(point) => {
        freezer := Ink.freezer()
        pad.tail = 0
        pad.points = 1
        pad.live = Some(
          living({
            id: fresh(),
            order: nextOrder(),
            raw: [point],
            ink: inkNow(pad),
            brush: brushNow(pad),
            width: pad.settings.width,
            pressure: ?(pad.settings.pressure ? Some(true) : None),
            line: Bezier(freezer.contents.curves),
            area: ?(pad.settings.tool == "paint" ? Some([]) : None),
          }),
        )
      }
    | Extends(point) =>
      switch pad.erasing {
      | Some(last) => {
          erases(pad, last, point)
          pad.erasing = Some(point)
        }
      | None =>
        pad.live->Option.forEach(live =>
          switch live.raw->Array.at(-1) {
          | Some(last) if last.x == point.x && last.y == point.y => ()
          | _ => {
              live.raw->Array.push(point)
              pad.points = live.raw->Array.length
              if !isArea(live) {
                Brush.freezes(brushOf(live), freezer.contents, live.raw, pad.settings, ~lifted=false)
                pad.tail = freezer.contents.tail
              }
            }
          }
        )
      }
    | Ends if pad.erasing != None => {
        pad.outcome = "no ink: eraser"
        pad.erasing = None
        erased.contents->Option.forEach(before => {
          let now = pad.strokes
          let changed =
            before->Array.length != now->Array.length ||
              before->Array.someWithIndex((stroke, index) => stroke !== now->Array.getUnsafe(index))
          if changed {
            remembers(pad, before)
          }
        })
        erased := None
      }
    | Ends =>
      pad.live->Option.forEach(live => {
        let raw = live.raw->Array.copy
        let before = pad.strokes
        let line: Ink.line = switch (isArea(live), raw) {
        | (true, _) => Straight(raw)
        | (false, [one]) => Single(one)
        | _ => {
            Brush.freezes(brushOf(live), freezer.contents, raw, pad.settings, ~lifted=true)
            Bezier(freezer.contents.curves)
          }
        }
        pad.live = None
        pad.tail = 0
        pad.points = 0
        pad.outcome = isArea(live) ? "added: paint area" : "added"
        stores(pad, [...before, {...live, raw, line}])
        remembers(pad, before)
      })
    // The host may take a tap, at its point of the pad: the tray then stays
    // as it is. Else a tap clears a selection, wherever it lands, and
    // selects nothing: a loop selects. With no selection, it hides the tray
    // or shows it.
    | Taps(spot) if onTap->Option.mapOr(false, takes => takes(spot)) => ()
    | Taps(spot) =>
      if pad.selection->Array.length > 0 {
        pad.selection = []
      } else {
        if pad.trayHidden {
          pad.trayAt = Some(shownAt(pad, spot))
        }
        pad.trayHidden = !pad.trayHidden
        tells(pad)
      }
    // While something is selected, a drag from the handle at the top left
    // corner of its frame resizes it, and any other drag moves it. Any other
    // drag, on ink or not, records its path until it chooses: a scroll
    // starts from there, and a loop keeps the path from where the finger
    // touched. A touch never selects a stroke.
    | Grabs(at) =>
      pad.hand = if onHandle(pad, at) {
        Sizing
      } else if pad.selection->Array.length > 0 {
        Moving
      } else {
        pad.scrub = [{x: at.x, y: at.y, p: 1.}]
        pad.scrubTip = None
        Undecided
      }
    | Decides(Scroll) if pad.hand == Undecided => {
        pad.hand = Scrolling
        pad.scrub = []
        pad.scrubTip = None
      }
    | Decides(Loop) if pad.hand == Undecided => pad.hand = Circling
    | Decides(_) => ()
    | Drags(delta) if pad.hand == Scrolling => pad.view = {...pad.view, y: pad.view.y -. delta.y}
    | Drags(delta) if pad.hand == Circling || pad.hand == Undecided =>
      switch pad.scrub->Array.at(-1) {
      | Some(last) => {
          // The finger draws a loop: what it circles is selected when it lifts.
          let tip = pad.scrubTip->Option.getOr(last)
          let next: Ink.point = {x: tip.x +. delta.x, y: tip.y +. delta.y, p: 1.}
          pad.scrubTip = Some(next)
          if Ink.distance(next, last) >= step /. pad.view.zoom {
            pad.scrub = [...pad.scrub, next]
          }
        }
      | None => ()
      }
    | Drags(_) if pad.hand == Lifted => ()
    | Drags(delta) => pad.moved = {x: pad.moved.x +. delta.x, y: pad.moved.y +. delta.y}
    | Drops(speed) if pad.hand == Scrolling => {
        pad.hand = Lifted
        pad.scrub = []
        if Math.abs(speed.y) > fastest {
          pad.glide = Some(-.speed.y /. pad.view.zoom)
        }
      }
    | Drops(_) if pad.hand != Moving && pad.hand != Sizing => {
        let circled = pad.hand == Circling
        pad.hand = Lifted
        if circled && pad.scrub->Array.length > 0 {
          pad.scrubTip->Option.forEach(tip => pad.scrub = [...pad.scrub, tip])
          pad.selection = circles(pad)
        }
        pad.scrub = []
        pad.scrubTip = None
      }
    | Drops(_) => {
        let shift = shiftOf(pad)
        let sizing = pad.hand == Sizing
        pad.hand = Lifted
        pad.moved = {x: 0., y: 0.}
        if shift.k != 1. || shift.offset.x != 0. || shift.offset.y != 0. {
          let before = pad.strokes
          let selected = Set.fromArray(pad.selection)
          stores(
            pad,
            pad.strokes->Array.map(stroke =>
              selected->Set.has(stroke.id)
                ? {
                    ...stroke,
                    raw: stroke.raw->Array.map(point => Ink.shifted(point, shift)),
                    line: Ink.shiftedLine(lineOf(stroke, pad.settings), shift),
                    width: ?(
                      sizing
                        ? Some(Tray.stepWidth(widthOf(stroke, pad.settings) *. shift.k, 0))
                        : stroke.width
                    ),
                    area: ?(
                      stroke.area->Option.map(area =>
                        area->Array.map(
                          (cut): Ink.cut => {
                            a: Ink.shifted(cut.a, shift),
                            b: Ink.shifted(cut.b, shift),
                            width: cut.width *. shift.k,
                          },
                        )
                      )
                    ),
                  }
                : stroke
            ),
          )
          remembers(pad, before)
        }
      }
    | Views(view) => pad.view = view
    }
  let setsWell = (pad: t, index, well: option<Tray.well>) => {
    pad.wells->Array.setUnsafe(index, well)
    tells(pad)
  }
  let restyledAll = (pad: t, strokes: array<stroke>, ~color, ~brush) => {
    let selected = Set.fromArray(pad.selection)
    strokes->Array.map(stroke => selected->Set.has(stroke.id) ? restyled(pad, stroke, ~color, ~brush) : stroke)
  }
  let partsOf = (reach: Tray.reach) =>
    switch reach {
    | Tint(color) => (Some(Color.hex(color)), None)
    | Width(width, opacity) => (None, Some((width, opacity)))
    }
  // The selected strokes take a color, a brush, or both, as one step of the
  // history, from where they were before the pen moved. It answers whether
  // they changed.
  let restyles = (pad: t, ~color, ~brush) => {
    let before = pending.contents->Option.getOr(pad.strokes)
    pending := None
    showing := None
    let after = restyledAll(pad, before, ~color, ~brush)
    let changed = after->Array.someWithIndex((stroke, index) => stroke !== before->Array.getUnsafe(index))
    if changed {
      stores(pad, after)
      remembers(pad, before)
    } else if pad.strokes !== before {
      stores(pad, before)
    }
    changed
  }
  // While the pen moves on the tray, the selected strokes show what the lift
  // would give. When nothing would, they are as before.
  let shows = (pad: t) =>
    switch (Tray.reached(pad.tray), selects(pad)) {
    | (Some(reach), true) if showing.contents != Some(reach) => {
        let before = pending.contents->Option.getOr(pad.strokes)
        let (color, brush) = partsOf(reach)
        pending := Some(before)
        showing := Some(reach)
        stores(pad, restyledAll(pad, before, ~color, ~brush))
      }
    | (Some(_), true) => ()
    | _ => {
        pending.contents->Option.forEach(before => stores(pad, before))
        pending := None
        showing := None
      }
    }
  // The pen takes what a well holds, and keeps the rest. With a selection,
  // the selected strokes take its color and its brush, and the pen keeps
  // all it has. It answers whether the selected strokes changed.
  let takesWell = (pad: t, well: Tray.well) =>
    if selects(pad) && (well.color != None || well.width != None) {
      restyles(pad, ~color=well.color, ~brush=well.width->Option.map(width => (width, Tray.opacityOf(well))))
    } else {
      let settings = pad.settings
      setting(
        pad,
        {
          ...settings,
          color: well.color->Option.getOr(settings.color),
          tool: well.color != None && settings.tool == "eraser" ? "ink" : settings.tool,
          width: well.width->Option.getOr(settings.width),
          opacity: well.width == None ? settings.opacity : Tray.opacityOf(well),
          pressure: well.pressure->Option.getOr(settings.pressure),
          drop: well.drop->Option.getOr(settings.drop),
        },
      )
      false
    }
  let next = (all: array<string>, now: string) =>
    all->Array.getUnsafe(mod(all->Array.indexOf(now) + 1, all->Array.length))
  let places = (pad: t, at: Ink.place) => {
    let inside = Tray.placed({x: at.x, y: at.y}, ~window=pad.window, ~panel=pad.panel, ~board=boardOn(pad))
    pad.trayAt = Some({x: inside.x, y: inside.y})
  }
  let penPaint = (pad: t) => Color.ofHex(shownColor(pad, penColor(pad)))
  let paints = (pad: t) => pad.painted = pad.painted + 1
  let erasing = (pad: t) => pad.settings.tool == "eraser"
  let appliesTray = (pad: t, action: Tray.action) =>
    switch action {
    | Takes(index) if fixed(pad, index) =>
      if index < 5 {
        takesWell(pad, {color: Tray.teacher(index)})->ignore
      }
    | Takes(index) =>
      switch wellOf(pad, index) {
      | Some(well) => {
          let before = pending.contents->Option.getOr(pad.strokes)
          tapped := (takesWell(pad, well) ? Some(before) : None)
        }
      | None => setsWell(pad, index, Some({color: penColor(pad)}))
      }
    // The tap of a double tap gave the selected strokes nothing: its step
    // of the history goes away.
    | Untaps(_) => {
        switch (tapped.contents, past.contents->Array.at(-1)) {
        | (Some(before), Some(last)) if before === last => {
            stores(pad, before)
            past := past.contents->Array.slice(~start=0, ~end=past.contents->Array.length - 1)
            keepsHistory(pad)
          }
        | _ => ()
        }
        tapped := None
      }
    // With a selection, the well keeps what it holds.
    | Colors(index, color) => {
        let color = Color.hex(color)
        if !selects(pad) {
          setsWell(pad, index, Some({...wellOf(pad, index)->Option.getOr({}), color}))
        }
        takesWell(pad, {color: color})->ignore
      }
    | Brushes(index, width, opacity) => {
        if !selects(pad) {
          setsWell(pad, index, Some({...wellOf(pad, index)->Option.getOr({}), width, opacity}))
        }
        takesWell(pad, {width, opacity})->ignore
      }
    | Erases(eraser) => setting(pad, {...pad.settings, eraser, tool: "eraser"})
    | Clears(index) => setsWell(pad, index, None)
    | Options(index, opt) => {
        let well = wellOf(pad, index)->Option.getOr({})
        let drop = switch opt {
        | Keep => "keep"
        | Clean => "clean"
        | Refill => "refill"
        }
        if well.drop == Some(drop) {
          setsWell(pad, index, Tray.kept({...well, drop: ?None}))
        } else {
          setsWell(pad, index, Some({...well, drop}))
          takesWell(pad, {drop: drop})->ignore
        }
      }
    | Pressures(index, pressure) => {
        setsWell(pad, index, Some({...wellOf(pad, index)->Option.getOr({}), pressure}))
        takesWell(pad, {pressure: pressure})->ignore
      }
    | Acts(Undo) => undo(pad)
    | Acts(Redo) => redo(pad)
    | Acts(Eraser) => setting(pad, {...pad.settings, tool: pad.settings.tool == "eraser" ? "ink" : "eraser"})
    | Acts(Paint) => setting(pad, {...pad.settings, tool: pad.settings.tool == "paint" ? "ink" : "paint"})
    | Acts(Pressure) => setting(pad, {...pad.settings, pressure: !pad.settings.pressure})
    | Acts(Picker) => ()
    | Picks(picker) => setting(pad, {...pad.settings, picker})
    | Acts(Settings) => {
        pad.panel = !pad.panel
        pad.trayAt->Option.forEach(at => places(pad, at))
      }
    | Flips(Hand) => setting(pad, {...pad.settings, hand: flipped(pad.settings.hand, "right", "left")})
    | Flips(Theme) => onTheme->Option.forEach(tell => tell(flipped(pad.theme, "light", "dark")))
    | Flips(Water) => setting(pad, {...pad.settings, paper: flipped(pad.settings.paper, "strokes", "wet")})
    | Flips(Drop) => setting(pad, {...pad.settings, drop: next(Tray.drops, pad.settings.drop)})
    // A drag changes only the place. The host hears it at the lift.
    | Carries(dx, dy) => {
        let at = trayPlace(pad)
        places(pad, {x: at.x +. dx, y: at.y +. dy})
      }
    // A tap of the eraser rubs. A tap on paint takes its color. A tap of the
    // pen on an empty place lays one touch of its color. The host hears the
    // paint with the settings.
    | Dabs(at, kind) => {
        let p = onBoard(pad, at)
        switch (Board.at(pad.board, p), kind) {
        | (_, Pen) if erasing(pad) => {
            Board.rub(pad.board, p, p, pad.settings.eraser)
            paints(pad)
            tells(pad)
          }
        | (Some(color), _) => takesWell(pad, {color: Color.hex(color)})->ignore
        | (None, Pen) => {
            Board.dab(pad.board, penPaint(pad), p)->ignore
            paints(pad)
            tells(pad)
          }
        | (None, Touch) => ()
        }
      }
    // A stroke that starts on paint takes that paint, and one that starts
    // on an empty place takes the pen's color.
    | Begins(at) => {
        let p = onBoard(pad, at)
        brush := switch (erasing(pad), Board.at(pad.board, p)) {
          | (true, _) => None
          | (false, Some(under)) => Some(Board.dab(pad.board, under, p))
          | (false, None) => Some(Board.dab(pad.board, penPaint(pad), p))
          }
        paints(pad)
      }
    | Smears(a, b) => {
        let (a, b) = (onBoard(pad, a), onBoard(pad, b))
        switch brush.contents {
        | Some(color) => brush := Some(Board.smear(pad.board, color, a, b))
        | None => Board.rub(pad.board, a, b, pad.settings.eraser)
        }
        paints(pad)
      }
    // The lift takes the paint under the pen, or off the board the paint of
    // the brush.
    | Lifts(at) => {
        switch brush.contents {
        | Some(color) =>
          takesWell(pad, {color: Color.hex(Board.at(pad.board, onBoard(pad, at))->Option.getOr(color))})->ignore
        | None => tells(pad)
        }
        brush := None
      }
    }
  carve(({derived}) => {
    strokes: freeze([]),
    live: None,
    tail: 0,
    points: 0,
    selection: [],
    selectionBox: derived(selectionBoxOf),
    selectionLook: derived(selectionLookOf),
    pane: {width: 1000., height: 800.},
    paneAt: {x: 0., y: 0.},
    crossAt: derived(crossOf),
    view: origin,
    wells,
    trayAt,
    home: {x: 16., y: 16.},
    trayHidden: readHidden(settings),
    board: freeze(board),
    painted: 0,
    tray: Idle,
    panel: false,
    window: {width: 1024., height: 768.},
    wet,
    settings: settings->Option.mapOr(Ink.defaults, read),
    theme: "light",
    effect: [],
    host: (0., 0., 0., 0.),
    backdrop: None,
    glaze: false,
    tokens: Ink.noTokens,
    undoable: false,
    redoable: false,
    erasing: None,
    outcome: "",
    touchesFrozen: false,
    gesture: Idle,
    hand: Lifted,
    glide: None,
    moved: {x: 0., y: 0.},
    scrub: [],
    scrubTip: None,
    themeSwitch: onTheme != None,
    takes: derived(pad =>
      event =>
        batch(() => {
          switch event {
          | Gesture.Down(_) => {
              pad.glide = None
              // A touch on the page closes the hexagons of the palettes.
              switch pad.tray {
              | Picking({id: None}) => pad.tray = Idle
              | _ => ()
              }
            }
          | _ => ()
          }
          watches(pad, Freeze.hears(watch.contents, event))
          let (next, actions) = Gesture.step(pad.gesture, event, pad.view)
          pad.gesture = next
          actions->Array.forEach(action => applies(pad, action))
        })
    ),
    trays: derived(pad =>
      event =>
        batch(() => {
          switch event {
          | Tray.Down({kind: Pen}, _) => watches(pad, Freeze.start)
          | _ => ()
          }
          let carried = switch pad.tray {
          | Carrying(_) => true
          | _ => false
          }
          let (next, actions) = Tray.step(pad.tray, event, trayContext(pad))
          pad.tray = next
          actions->Array.forEach(action => appliesTray(pad, action))
          shows(pad)
          if carried && next == Idle {
            tells(pad)
          }
        })
    ),
    fits: derived(pad =>
      window =>
        batch(() => {
          pad.window = window
          pad.trayAt->Option.forEach(at => places(pad, at))
        })
    ),
    glides: derived(pad =>
      ms =>
        batch(
          () =>
            pad.glide->Option.forEach(
              speed => {
                let view = {...pad.view, y: pad.view.y +. speed *. ms}
                let slower = speed *. Math.exp(-.ms /. friction)
                pad.glide = Math.abs(slower *. view.zoom) < slowest ? None : Some(slower)
                pad.view = view
              },
            ),
        )
    ),
    deletes: derived(pad =>
      () =>
        batch(() => {
          let before = pad.strokes
          stores(pad, pad.strokes->Array.filter(stroke => !(pad.selection->Array.includes(stroke.id))))
          pad.selection = []
          remembers(pad, before)
        })
    ),
    sets: derived(pad =>
      settings => {
        pad.settings = settings
        tells(pad)
      }
    ),
    loads: derived(pad =>
      strokes =>
        batch(() => {
          past := []
          future := []
          keepsHistory(pad)
          orders :=
            strokes->Array.reduce(0, (most, stroke) => Math.Int.max(most, stroke.order->Option.getOr(0)))
          pad.selection = []
          pad.live = None
          pad.points = 0
          stores(pad, strokes)
        })
    ),
    // A frozen backdrop keeps its images as they are, with no proxy: the GPU
    // reads no proxy.
    lays: derived(pad => backdrop => pad.backdrop = backdrop->Option.map(freeze)),
    shoots: None,
    snapshot: derived(pad =>
      (~x, ~y, ~width, ~height, ~scale) =>
        Promise.resolve(shoot(pad, ~x, ~y, ~width, ~height, ~scale))
    ),
    clears: derived(pad =>
      () =>
        batch(() => {
          stores(pad, [])
          pad.live = None
          pad.tail = 0
          pad.points = 0
          pad.selection = []
          pad.scrub = []
          pad.scrubTip = None
          pad.gesture = Idle
          pad.erasing = None
          past := []
          future := []
          keepsHistory(pad)
        })
    ),
  })
}
