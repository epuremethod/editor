open EpureVitest

// Steps for Tray.feature. The tray takes its own pointer events, in window
// pixels, with the cell they started on. The timers of the view are counted
// here: a hold comes after `Tray.holdOf` ms, and undo repeats each
// `Tray.again` ms. A clock gives each event its time, and each new touch
// comes a second after the last event.

let names = [
  ("text", 0),
  ("accent", 1),
  ("red", 2),
  ("blue", 3),
  ("amber", 4),
  ("empty", 5),
  ("brush 1.5", 8),
  ("brush 3", 9),
  ("brush 8", 10),
  ("highlighter", 11),
]

let indexOf = (name: string) =>
  switch names->Array.find(((one, _)) => one == name) {
  | Some((_, index)) => index
  | None => JsError.throwWithMessage(`no well named ${name}`)
  }

let toolOf = (name: string): Tray.tool =>
  switch name {
  | "undo" => Undo
  | "redo" => Redo
  | "eraser" => Eraser
  | "paint" => Paint
  | "pressure" => Pressure
  | "picker" => Picker
  | "settings" => Settings
  | _ => JsError.throwWithMessage(`no tool named ${name}`)
  }

let toolName = (tool: Tray.tool) =>
  switch tool {
  | Undo => "undo"
  | Redo => "redo"
  | Eraser => "eraser"
  | Paint => "paint"
  | Pressure => "pressure"
  | Picker => "picker"
  | Settings => "settings"
  }

let extraOf = (name: string): Tray.extra =>
  switch name {
  | "hand" => Hand
  | "theme" => Theme
  | "water" => Water
  | "drop" => Drop
  | _ => JsError.throwWithMessage(`no switch named ${name}`)
  }

let extraName = (extra: Tray.extra) =>
  switch extra {
  | Hand => "hand"
  | Theme => "theme"
  | Water => "water"
  | Drop => "drop"
  }

let choiceName = (choice: Tray.choice) =>
  switch choice {
  | Change(Wider) => "wider"
  | Change(Thinner) => "thinner"
  | Change(More) => "more"
  | Change(Less) => "less"
  | Pressure => "pressure"
  | Settings => "settings"
  | Clear => "clear"
  | Drop => "drop"
  | Opt(Keep) => "keep"
  | Opt(Clean) => "clean"
  | Opt(Refill) => "refill"
  }

let finger = 20

@module("node:fs") external readFileSync: ('path, string) => string = "readFileSync"

let penCss = () => readFileSync(%raw(`new URL("../view/pen.css", import.meta.url)`), "utf8")

let starts: array<(string, Color.t)> = [
  ("red", {l: 0.6491, c: 0.2367, h: 27.}),
  ("yellow", {l: 0.8863, c: 0.1801, h: 95.}),
  ("green", {l: 0.8817, c: 0.2226, h: 150.}),
  ("cyan", {l: 0.8707, c: 0.1481, h: 200.}),
  ("blue", {l: 0.6065, c: 0.1998, h: 255.}),
  ("magenta", {l: 0.6652, c: 0.3033, h: 330.}),
]

let startOf = (name: string) =>
  switch starts->Array.find(((one, _)) => one == name) {
  | Some((_, color)) => color
  | None => JsError.throwWithMessage(`no start color named ${name}`)
  }

// A well keeps its color in eight bits a channel: a start color comes back
// within 0.005 of lightness and of strength, and within 1° of hue.
let near = (a: Color.t, b: Color.t) => {
  let turn = Float.mod(Math.abs(a.h -. b.h), 360.)
  Math.abs(a.l -. b.l) < 0.005 && Math.abs(a.c -. b.c) < 0.005 && Math.min(turn, 360. -. turn) < 1.
}

given("a blank pad with its first tray", ({step}) => {
  let host = Fixture.host()
  let wet = ref(false)
  let themed = ref(false)
  // The taps the host takes, and where they were.
  let takesTaps = ref(false)
  let taken: array<Gesture.spot> = []
  let make = () =>
    Pad.make(
      ~settings=?host.saved,
      ~onSettings=json => {
        host.saved = Some(json)
        host.heard->Array.push(json)
      },
      ~onTheme=?(themed.contents ? Some(_ => ()) : None),
      ~onTap=?(takesTaps.contents
        ? Some(
            spot => {
              taken->Array.push(spot)
              true
            },
          )
        : None),
      ~wet=wet.contents,
    )
  let pad = ref(make())
  let first = Tray.first()
  // Where the pointer on the tray is, and where it went down.
  let at: ref<Tray.spot> = ref({Gesture.x: 0., y: 0.})
  let press: ref<Tray.spot> = ref({Gesture.x: 0., y: 0.})
  let drew = Array.make(~length=Tray.wells, 0)

  let place = (): Tray.spot => {
    let {x, y} = Pad.trayPlace(pad.contents)
    {x, y}
  }
  let middle = (index): Tray.spot => {
    let {x, y} = place()
    let left = pad.contents.settings.hand == "left" ? Tray.grip : 0.
    {
      x: x +. left +. (Int.toFloat(mod(index, Tray.cols)) +. 0.5) *. Tray.side,
      y: y +. (Int.toFloat(index / Tray.cols) +. 0.5) *. Tray.side,
    }
  }
  let now = ref(0.)
  let pointer = (~id, ~kind, spot: Tray.spot): Tray.pointer => {id, kind, x: spot.x, y: spot.y, t: now.contents}
  let down = (~id=Fixture.pen, ~kind=Gesture.Pen, ~after=1000., cell: Tray.cell, spot: Tray.spot) => {
    now := now.contents +. after
    at := spot
    press := spot
    pad.contents.trays(Down(pointer(~id, ~kind, spot), cell))
  }
  let crossing: ref<option<Tray.spot>> = ref(None)
  // The color under the pen on the ring, after its last move.
  let lastUnder: ref<option<Color.t>> = ref(None)
  let centerBefore: ref<option<Tray.spot>> = ref(None)
  let center = () =>
    switch Tray.menuOf(pad.contents.tray) {
    | Some({phase: Coloring({ring})}) => Some(ring.apex)
    | _ => None
    }
  let moves = (~id=Fixture.pen, ~kind=Gesture.Pen, spot: Tray.spot) => {
    let from = at.contents
    let was = center()
    at := spot
    pad.contents.trays(Move(pointer(~id, ~kind, spot)))
    switch Tray.menuOf(pad.contents.tray) {
    | Some({phase: Coloring({ring})}) =>
      lastUnder := Some(Rings.valueAt(ring.base, ring.param, Rings.inRing(ring, spot).f, pad.contents.settings.gaps))
    | _ => ()
    }
    if was != None && center() != was {
      crossing := Some(from)
      centerBefore := was
    }
  }
  let lifts = (~id=Fixture.pen, ~kind=Gesture.Pen) =>
    pad.contents.trays(Up(pointer(~id, ~kind, at.contents)))
  let taps = (~id=Fixture.pen, ~kind=Gesture.Pen, cell, spot) => {
    down(~id, ~kind, cell, spot)
    lifts(~id, ~kind)
  }
  // The pointer stays on a cell for some ms, with the timers of the view, then lifts.
  let stays = (~id=Fixture.pen, ~kind=Gesture.Pen, cell: Tray.cell, spot, ms: float, ~lift=true) => {
    down(~id, ~kind, cell, spot)
    now := now.contents +. ms
    let hold = Int.toFloat(Tray.holdOf(cell, kind))
    if ms >= hold {
      pad.contents.trays(Held(id))
      let left = ref(ms -. hold)
      while left.contents >= Int.toFloat(Tray.again) {
        pad.contents.trays(Again(id))
        left := left.contents -. Int.toFloat(Tray.again)
      }
    }
    if lift {
      lifts(~id, ~kind)
    }
  }
  let holds = name => stays(Well(indexOf(name)), middle(indexOf(name)), 150., ~lift=false)
  let menu = () =>
    switch Tray.menuOf(pad.contents.tray) {
    | Some(menu) => menu
    | None => JsError.throwWithMessage("no ring is open")
    }
  let current = () =>
    switch menu().phase {
    | Coloring({ring}) => ring
    | _ => JsError.throwWithMessage("the ring shows no color")
    }
  let group = () =>
    switch menu().phase {
    | Hexagons({groups}) => groups->Array.getUnsafe(groups->Array.length - 1)
    | _ => JsError.throwWithMessage("no hexagons are open")
    }
  // The color of the hexagon that the pen moved to.
  let reached = ref(None)
  let drags = (~id, ~kind, cell, from: Tray.spot, dx, dy) => {
    down(~id, ~kind, cell, from)
    [0.25, 0.5, 0.75, 1.]->Array.forEach(t => moves(~id, ~kind, {x: from.x +. dx *. t, y: from.y +. dy *. t}))
    lifts(~id, ~kind)
  }
  let well = name => Pad.wellOf(pad.contents, indexOf(name))
  let gives = (name, change: Tray.well => Tray.well) =>
    pad.contents.wells->Array.setUnsafe(indexOf(name), Some(change(well(name)->Option.getOr({}))))
  let line = () => Fixture.only(pad.contents)
  let heightOf = index => 300. +. Int.toFloat(index) *. 40.
  let draws = count => {
    let drawn = pad.contents.strokes->Array.length
    for index in drawn + 1 to drawn + count {
      let y = heightOf(index)
      Fixture.draws(pad.contents, Fixture.points(`100,${Float.toString(y)} 160,${Float.toString(y)} 220,${Float.toString(y)}`))
    }
  }
  let nth = (index: int) =>
    pad.contents.strokes[index - 1]->Option.getOrThrow(
      ~message=`the page has no line ${index->Int.toString}`,
    )
  // A pen crosses an edge: it does not jump over it. A glide moves in steps
  // of 2 px, and stops early when `stops` says so.
  let glides = (path: float => Tray.spot, length, ~stops=() => false) => {
    let count = Math.Int.max(1, Math.ceil(length /. 2.)->Float.toInt)
    let index = ref(1)
    while index.contents <= count {
      moves(path(Int.toFloat(index.contents) /. Int.toFloat(count)))
      index := (stops() ? count + 1 : index.contents + 1)
    }
  }
  let glidesTo = (to: Tray.spot, ~stops=?) => {
    let from = at.contents
    glides(t => Rings.add(from, Rings.scale(Rings.sub(to, from), t)), Rings.dist(from, to), ~stops?)
  }
  let form = () => Tray.menuOf(pad.contents.tray)->Option.flatMap(Tray.toolsOf)
  let tools = () => form()->Option.mapOr([], Around.places)
  let names = places => places->Array.map(((choice, _)) => choiceName(choice))->Array.join(", ")
  // The pen glides to the hexagon of a tool, and stops as soon as it is on it,
  // or as soon as its hexagon opens a form around it.
  let moveTo = (name: string) => {
    let (choice, spot) =
      tools()
      ->Array.find(((choice, _)) => choiceName(choice) == name)
      ->Option.getOrThrow(~message=`the tools show no ${name}`)
    let reached = () =>
      switch menu().phase {
      | Lining(_) => true
      | Tools({form, on}) => on == Some(choice) || Rings.dist(form.center, spot) < 1.
      | _ => false
      }
    glidesTo(spot, ~stops=reached)
  }

  step("the pen is set to the width {number} at {number}%", (width, percent) =>
    pad.contents.sets({...pad.contents.settings, width, opacity: percent /. 100.})
  )
  step("the pen's pressure is set {string}", (state: string) =>
    pad.contents.sets({...pad.contents.settings, pressure: state == "on"})
  )
  step("the {string} well is given the pressure {string}", (name, state: string) =>
    gives(name, well => {...well, pressure: state == "on"})
  )
  step("the host allows wet paper", () => {
    wet := true
    pad := make()
  })
  step("the host gives the theme switch", () => {
    themed := true
    pad := make()
  })
  step("the host takes the finger taps", () => {
    takesTaps := true
    pad := make()
  })
  step("the host has the tap at ({number},{number})", (x, y) =>
    expect(taken).toEqual([({x, y}: Gesture.spot)])
  )
  step("a left hand", () => pad.contents.sets({...pad.contents.settings, hand: "left"}))
  step("the tray is at ({number},{number}) in a window of {number} by {number}", (x, y, width, height) => {
    pad.contents.fits({width, height})
    pad.contents.trayAt = Some({x, y})
  })
  step("the window becomes {number} by {number}", (width, height) => pad.contents.fits({width, height}))
  step("the host loads the pad again from its settings", () => pad := make())
  step("the theme becomes dark", () => pad.contents.theme = "dark")
  step("the page gives the purple {string}", purple =>
    pad.contents.tokens = {...Ink.noTokens, purple}
  )
  let saves = (name, value: JSON.t) => {
    let fields = switch host.saved {
    | Some(Object(fields)) => fields->Dict.copy
    | _ => Dict.make()
    }
    fields->Dict.set(name, value)
    host.saved = Some(Object(fields))
  }
  step("the host saved the color {string}", color => saves("color", String(color)))
  step("the host saved the {string} well as {string}", (name, _) => {
    let wells = Tray.first()->Array.map(well => Pad.json(well))
    wells->Array.setUnsafe(indexOf(name), Number(3.))
    saves("wells", Array(wells))
  })
  step("the wells are watched", () =>
    drew->Array.forEachWithIndex((_, index) => {
      let seen = ref(false)
      let read = ref(None)
      Tilia.observe(() => {
        read := pad.contents.wells->Array.getUnsafe(index)
        if seen.contents {
          drew->Array.setUnsafe(index, drew->Array.getUnsafe(index) + 1)
        }
        seen := true
      })->ignore
    })
  )

  let tapsWell = name => taps(Well(indexOf(name)), middle(indexOf(name)))
  step("the pen taps the {string} well", tapsWell)
  step("the pen tapped the {string} well", tapsWell)
  let toolMiddle = name =>
    Tray.middleOf(
      ~column=Tray.columnOf(toolOf(name)),
      ~row=Tray.rows,
      ~place=place(),
      ~hand=pad.contents.settings.hand,
    )
  let tapsTool = name => taps(Tool(toolOf(name)), toolMiddle(name))
  step("the pen taps the tool {string}", tapsTool)
  step("the pen tapped the tool {string}", tapsTool)
  step("a finger tapped the tool {string}", name =>
    taps(~id=finger, ~kind=Touch, Tool(toolOf(name)), toolMiddle(name))
  )
  step("the pen touches the tool {string}", name => down(Tool(toolOf(name)), toolMiddle(name)))
  let holdsTool = name => {
    let cell: Tray.cell = Tool(toolOf(name))
    stays(cell, toolMiddle(name), Int.toFloat(Tray.holdOf(cell, Pen)), ~lift=false)
  }
  step("the pen holds the tool {string}", holdsTool)
  step("the pen held the tool {string}", holdsTool)
  let palettesForm = () => Tray.palettesOf(pad.contents.tray, ~hand=pad.contents.settings.hand)
  let palettes = () => palettesForm()->Option.mapOr([], Around.places)
  let paletteAt = sign =>
    palettes()
    ->Array.find(((palette, _)) => palette.sign == sign)
    ->Option.getOrThrow(~message=`no hexagon of the palette ${sign} is open`)
  let tapsPalette = (~id=Fixture.pen, ~kind=Gesture.Pen, sign) => {
    let (palette, spot) = paletteAt(sign)
    taps(~id, ~kind, Palette(palette.picker), spot)
  }
  step("the pen taps the palette {string}", sign => tapsPalette(sign))
  step("a finger taps the palette {string}", sign => tapsPalette(~id=finger, ~kind=Touch, sign))
  step("the pen moves to the palette {string}", sign => glidesTo(paletteAt(sign)->Pair.second))
  step("the picker shows All colors", () => pad.contents.sets({...pad.contents.settings, picker: "P"}))
  step("the picker shows the Teacher colors", () => pad.contents.sets({...pad.contents.settings, picker: "T"}))
  step("the pen taps the switch {string}", name => taps(Extra(extraOf(name)), place()))
  step("the pen stays {number} ms on the {string} well", (ms, name) =>
    stays(Well(indexOf(name)), middle(indexOf(name)), ms, ~lift=false)
  )
  step("a finger stays {number} ms on the {string} well", (ms, name) =>
    stays(~id=finger, ~kind=Touch, Well(indexOf(name)), middle(indexOf(name)), ms, ~lift=false)
  )
  step("the pen stays {number} ms on the tool {string}", (ms, name) =>
    stays(Tool(toolOf(name)), place(), ms)
  )
  step("the pen holds the {string} well", holds)
  step("the pen held the {string} well", holds)
  let again = (~id=Fixture.pen, ~kind=Gesture.Pen, name, ms) =>
    down(~id, ~kind, ~after=ms, Well(indexOf(name)), middle(indexOf(name)))
  step("the pen touches the {string} well again after {number} ms", (name, ms) => again(name, ms))
  step("the pen touches the {string} well {number} px right of its middle after {number} ms", (name, dx, ms) => {
    let {x, y} = middle(indexOf(name))
    down(~after=ms, Well(indexOf(name)), {x: x +. dx, y})
  })
  step("a finger touches the {string} well again after {number} ms", (name, ms) =>
    again(~id=finger, ~kind=Touch, name, ms)
  )
  step("a finger tapped the {string} well", name => {
    down(~id=finger, ~kind=Touch, Well(indexOf(name)), middle(indexOf(name)))
    lifts(~id=finger, ~kind=Touch)
  })
  let opensTools = name => {
    tapsWell(name)
    again(name, 200.)
  }
  step("the pen opens the tools of the {string} well", opensTools)
  step("the pen opened the tools of the {string} well", opensTools)
  step("the pen lifts", () => lifts())
  step("the browser cancels the pen", () =>
    pad.contents.trays(Cancel(pointer(~id=Fixture.pen, ~kind=Pen, at.contents)))
  )
  step("the page is zoomed to {number}", zoom => pad.contents.view = {...pad.contents.view, zoom})
  step("the pen lifted", () => lifts())
  let radial = (center: Tray.spot, radius) => {
    let from = at.contents
    let to = Rings.add(center, Rings.scale(Rings.unit(Rings.sub(from, center)), radius))
    glides(t => Rings.add(from, Rings.scale(Rings.sub(to, from), t)), Rings.dist(from, to))
  }
  let arc = (center: Tray.spot, turn) => {
    let from = Rings.sub(at.contents, center)
    glides(t => Rings.add(center, Rings.turned(from, turn *. t)), Rings.magnitude(from) *. Math.abs(turn))
  }
  let quarterTurn = () => arc(current().apex, Math.Constants.pi /. 2.)
  step("the pen moves a quarter turn along the band", quarterTurn)
  step("the pen moved a quarter turn along the band", quarterTurn)
  step("the pen moves {number} px along the band", distance => {
    let center = current().apex
    arc(center, distance /. Rings.dist(at.contents, center))
  })
  step("the pen moves out of the band, away from the circle", () =>
    radial(current().apex, Rings.apexBack +. Rings.depth +. 10.)
  )
  let quarterAlong = name => {
    expect(Rings.paramName(current().param)).toBe(name)
    arc(current().apex, -.Math.Constants.pi /. 2.)
  }
  step("the pen moves a quarter turn along the ring of lightness", () => quarterAlong("lightness"))
  let inward = () => radial(current().apex, Rings.apexBack -. 6.)
  step("the pen moves back through the inner edge of the ring", inward)
  step("the pen moves on through the inner edge of the ring", inward)
  step("the pen moves back to where it touched the well", () => glidesTo(press.contents))
  step("the pen moves to the hexagon at the top", () => {
    let top = group()
    reached := Some(Rings.compassColor(top, 0))
    glidesTo(Rings.add(top.at, Rings.scale(Rings.compassDir(0), Rings.hop)))
  })
  let topHexagon: ref<option<Tray.spot>> = ref(None)
  step("the pen moves just past the edge of the hexagon at the top", () => {
    let center = group().at
    topHexagon := Some(Rings.add(center, Rings.scale(Rings.compassDir(0), Rings.hop)))
    glidesTo(Rings.add(center, Rings.scale(Rings.compassDir(0), Rings.hop /. 2. +. 1.)))
  })
  step("six hexagons are open around the hexagon at the top", () => {
    let top = topHexagon.contents->Option.getOrThrow(~message="the pen moved to no hexagon")
    expect(Rings.dist(group().at, top)).toBeLessThan(1.)
  })
  step("the pen moves to {string}", moveTo)
  step("the pen moved to {string}", moveTo)
  let by = (dx, dy) => glidesTo({x: at.contents.x +. dx, y: at.contents.y +. dy})
  step("the pen moves up {number} px", distance => by(0., -.distance))
  step("the pen moved up {number} px", distance => by(0., -.distance))
  step("the pen moves down {number} px", distance => by(0., distance))
  step("the pen moves left {number} px", distance => by(-.distance, 0.))
  step("the pen moves right {number} px", distance => by(distance, 0.))
  step("the pen moves to the place of {string}", name =>
    Tray.toolsAround(menu().origin, ~wet=pad.contents.wet, ~hand=pad.contents.settings.hand)
    ->Around.places
    ->Array.find(((choice, _)) => choiceName(choice) == name)
    ->Option.getOrThrow(~message=`the tools have no ${name}`)
    ->Pair.second
    ->glidesTo
  )
  let fingerDrags = (name, dx, dy) =>
    drags(~id=finger, ~kind=Touch, Well(indexOf(name)), middle(indexOf(name)), dx, dy)
  step("a finger drags from the {string} well by ({number},{number})", fingerDrags)
  step("a finger dragged from the {string} well by ({number},{number})", fingerDrags)
  step("the pen drags from the grip by ({number},{number})", (dx, dy) =>
    drags(~id=Fixture.pen, ~kind=Pen, Grip, place(), dx, dy)
  )
  step("the pen drags from the {string} well by ({number},{number})", (name, dx, dy) =>
    drags(~id=Fixture.pen, ~kind=Pen, Well(indexOf(name)), middle(indexOf(name)), dx, dy)
  )
  step("the pen draws a line on the page", () => draws(1))
  step("the pen drew {number} lines on the page", (count: int) => draws(count))
  let touches = () => pad.contents.takes(Down(Fixture.pointer(~id=Fixture.pen, ~kind=Pen, ~x=300., ~y=400.)))
  let fingerTaps = () => Fixture.taps(pad.contents, 300., 400.)
  step("one finger taps the page", fingerTaps)
  step("one finger tapped the page", fingerTaps)
  step("one finger taps the page at ({number},{number})", (x, y) => Fixture.taps(pad.contents, x, y))
  step("one finger tapped the page at ({number},{number})", (x, y) => Fixture.taps(pad.contents, x, y))
  step("the pane is at ({number},{number}) in the window", (x, y) => pad.contents.paneAt = {x, y})
  step("the tray is hidden", () => expect(pad.contents.trayHidden).toBe(true))
  step("the tray shows", () => expect(pad.contents.trayHidden).toBe(false))
  step("the pen touches the page", touches)
  step("the pen touched the page", touches)
  step("the pen moves {number} px on the page and lifts", distance => {
    pad.contents.takes(Move(Fixture.pointer(~id=Fixture.pen, ~kind=Pen, ~x=300. +. distance, ~y=400.)))
    pad.contents.takes(Up(Fixture.pointer(~id=Fixture.pen, ~kind=Pen, ~x=300. +. distance, ~y=400.)))
  })
  step("the pen lifts from the page", () =>
    pad.contents.takes(Up(Fixture.pointer(~id=Fixture.pen, ~kind=Pen, ~x=300., ~y=400.)))
  )

  let colorOf = name =>
    first->Array.getUnsafe(indexOf(name))->Option.flatMap(well => well.color)->Option.getOr("")
  step("the pen has the color of the {string} well", name =>
    expect(
      Pad.sameColor(pad.contents, Pad.penColor(pad.contents), well(name)->Option.flatMap(well => well.color)->Option.getOr("")),
    ).toBe(true)
  )
  step("the pen has the width {number} at {number}%", (width, percent) =>
    expect((pad.contents.settings.width, pad.contents.settings.opacity)).toEqual((width, percent /. 100.))
  )
  step("the pen's pressure is {string}", state => expect(pad.contents.settings.pressure ? "on" : "off").toBe(state))
  step("the tool is {string}", tool => expect(pad.contents.settings.tool).toBe(tool))
  step("the eraser has the width {number}", width => expect(pad.contents.settings.eraser).toBe(width))
  step("the line above the pen is {number} px wide", width =>
    expect(
      Tray.lineOf(pad.contents.tray)->Option.map(line => Tray.shownWidth(line, ~zoom=pad.contents.view.zoom)),
    ).toEqual(Some(width))
  )
  step("the line shows the width {number}", width =>
    expect(Tray.lineOf(pad.contents.tray)->Option.map(line => line.width)).toEqual(Some(width))
  )
  step("the host heard the tool {string}", tool =>
    expect(
      switch host.heard->Array.at(-1) {
      | Some(Object(fields)) => fields->Dict.get("tool")
      | _ => None
      },
    ).toEqual(Some(String(tool)))
  )
  step("the picker is {string}", picker => expect(pad.contents.settings.picker).toBe(picker))
  step("the hand is {string}", hand => expect(pad.contents.settings.hand).toBe(hand))
  step("the paper is {string}", paper => expect(pad.contents.settings.paper).toBe(paper))
  step("the {string} well holds the color of the {string} well", (name, other) =>
    expect(well(name)->Option.flatMap(well => well.color)).toEqual(Some(colorOf(other)))
  )
  step("the {string} well holds no brush", name =>
    expect(well(name)->Option.flatMap(well => well.width)).toEqual(None)
  )
  step("the {string} well holds no color", name =>
    expect(well(name)->Option.flatMap(well => well.color)).toEqual(None)
  )
  step("the {string} well holds the width {number} at {number}%", (name, width, percent) =>
    expect(well(name)->Option.map(well => (well.width, Tray.opacityOf(well)))).toEqual(
      Some((Some(width), percent /. 100.)),
    )
  )
  step("the {string} well holds the width {number} at less than {number}%", (name, width, percent) =>
    expect(well(name)->Option.map(well => (well.width, Tray.opacityOf(well) < percent /. 100.))).toEqual(
      Some((Some(width), true)),
    )
  )
  step("the {string} well is empty", name => expect(well(name)).toEqual(None))
  step("the {string} well keeps what it held", name =>
    expect(well(name)).toEqual(first->Array.getUnsafe(indexOf(name)))
  )
  step("the {string} well holds another hue", name => {
    let hue = color => Color.ofHex(Pad.shownColor(pad.contents, color)).h
    let now = well(name)->Option.flatMap(well => well.color)->Option.getOr("")
    expect(Math.abs(hue(now) -. hue(colorOf(name))) > 2.).toBe(true)
  })
  let shades = name => {
    let shade = color => Color.ofHex(Pad.shownColor(pad.contents, color))
    let now = well(name)->Option.flatMap(well => well.color)->Option.getOr("")
    (shade(now), shade(colorOf(name)))
  }
  step("the {string} well holds another lightness", name => {
    let (now, was) = shades(name)
    expect(Math.abs(now.l -. was.l) > 0.02).toBe(true)
  })
  // The well keeps its color in eight bits a channel, so its hue moves a little.
  step("the {string} well holds the same hue", name => {
    let (now, was) = shades(name)
    expect(Math.abs(now.h -. was.h) < 2.).toBe(true)
  })
  step("the {string} well has the pressure {string}", (name, state) =>
    expect(well(name)->Option.flatMap(well => well.pressure)).toEqual(Some(state == "on"))
  )
  step("the {string} well has no pressure", name =>
    expect(well(name)->Option.flatMap(well => well.pressure)).toEqual(None)
  )
  step("the {string} well has the outline", name => expect(Pad.hasWell(pad.contents, indexOf(name))).toBe(true))
  step("the {string} well has no outline", name => expect(Pad.hasWell(pad.contents, indexOf(name))).toBe(false))
  let hasColorOf = (stroke: Pad.stroke, name) =>
    expect(Ink.opaque(Look.colorOf(stroke, ~theme=pad.contents.theme, ~tokens=pad.contents.tokens))).toBe(
      Ink.opaque(Pad.shownColor(pad.contents, well(name)->Option.flatMap(well => well.color)->Option.getOr(""))),
    )
  let hasWidth = (stroke: Pad.stroke, width, percent) => {
    expect(Pad.widthOf(stroke, pad.contents.settings)).toBe(width)
    // The ink keeps its opacity in one byte.
    expect(Look.opacityOf(stroke, ~theme=pad.contents.theme)).toBeCloseTo(percent /. 100., ~digits=2)
  }
  step("the line has the color of the {string} well", name => hasColorOf(line(), name))
  step("the first line has the color of the {string} well", name => hasColorOf(nth(1), name))
  step("the second line has the color of the {string} well", name => hasColorOf(nth(2), name))
  let hasColor = (stroke: Pad.stroke, color: option<Color.t>) =>
    expect(Some(Ink.opaque(Look.colorOf(stroke, ~theme=pad.contents.theme, ~tokens=pad.contents.tokens)))).toEqual(
      color->Option.map(color => Ink.opaque(Color.hex(color))),
    )
  step("the first line has the color under the pen", () => hasColor(nth(1), lastUnder.contents))
  step("the first line has the color the pen reached", () => hasColor(nth(1), lastUnder.contents))
  step("the line has the width {number} at {number}%", (width, percent) => hasWidth(line(), width, percent))
  step("the second line has the width {number} at {number}%", (width, percent) =>
    hasWidth(nth(2), width, percent)
  )
  step("the first line has the width {number} at {number}%", (width, percent) =>
    hasWidth(nth(1), width, percent)
  )
  let circles = lines => {
    let (top, bottom) = (heightOf(1) -. 20., heightOf(lines) +. 18.)
    Fixture.traces(
      pad.contents,
      [(80., top), (240., top), (240., bottom), (80., bottom), (80., top +. 5.)]->Array.map(((x, y)): Ink.point => {
        x,
        y,
        p: 1.,
      }),
    )
  }
  step("a finger circled the first line", () => circles(1))
  step("a finger circles the first line", () => circles(1))
  step("a finger circled the first two lines", () => circles(2))
  step("the first line is selected", () => expect(pad.contents.selection).toEqual([nth(1).id]))
  step("the line shows the color {string}", color =>
    expect(Look.colorOf(line(), ~theme=pad.contents.theme, ~tokens=pad.contents.tokens)).toBe(color)
  )
  step("the line has place {number} of Teacher", (place: int) =>
    expect(
      switch line().ink {
      | Some(Cell({palette, place})) => Some((palette, place))
      | _ => None
      },
    ).toEqual(Some(("Teacher", place)))
  )
  step("the line has the text color of the dark theme", () => {
    let (_, dark) = Ink.text
    expect(Look.colorOf(line(), ~theme=pad.contents.theme, ~tokens=pad.contents.tokens)).toBe(Ink.opaque(dark))
  })
  step("the ring of the {string} well is open", name =>
    expect(Tray.menuOf(pad.contents.tray)->Option.map(menu => menu.well)).toEqual(Some(indexOf(name)))
  )
  step("no ring is open", () =>
    expect(
      switch Tray.menuOf(pad.contents.tray) {
      | Some({phase: Coloring(_) | Hexagons(_)}) => false
      | _ => true
      },
    ).toBe(true)
  )
  step("the pen is in the middle of the band of hues", () =>
    expect(Rings.inRing(current(), at.contents).forward).toBeCloseTo(Rings.depth /. 2., ~digits=6)
  )
  step("the band shows the color of the {string} well under the pen", name => {
    let first = current()
    let under = Rings.valueAt(first.base, first.param, Rings.inRing(first, at.contents).f, false)
    expect(Color.hex(under)).toBe(Color.hex(Color.ofHex(Pad.shownColor(pad.contents, colorOf(name)))))
  })
  let under = () => {
    let ring = current()
    Rings.valueAt(ring.base, ring.param, Rings.inRing(ring, at.contents).f, pad.contents.settings.gaps)
  }
  step("the band shows a middle green under the pen", () => expect(Color.hex(under())).toBe(Color.hex(Tray.green)))
  step("the {string} well shows the color under the pen", name =>
    expect(
      Tray.shownWell(pad.contents.tray, indexOf(name), well(name))->Option.flatMap(well => well.color),
    ).toEqual(Some(Color.hex(under())))
  )
  step("the inner edge of the band is {number} px from the center of the circle", radius =>
    expect(Rings.inRing(current(), Rings.add(current().apex, {x: 0., y: radius})).forward).toBe(0.)
  )
  step("the outer edge of the band is {number} px from the center of the circle", radius =>
    expect(Rings.inRing(current(), Rings.add(current().apex, {x: 0., y: radius})).forward).toBe(Rings.depth)
  )
  step("the center of the circle is {string} the pen", side => {
    let first = current()
    expect(first.apex.y > at.contents.y ? "under" : "above").toBe(side)
  })
  let sets = name => expect(Rings.paramName(current().param)).toBe(name)
  step("the ring of lightness is open", () => sets("lightness"))
  step("the band sets the {string}", sets)
  step("one ring is open", () => current()->ignore)
  step("the selected color shows at the center of the circle", () => {
    sets("hue")
    expect(Tray.swatch(menu())->Option.map(Pair.first)).toEqual(Some(current().apex))
  })
  step("the selected color shows at the center of the ring of lightness", () => {
    sets("lightness")
    expect(Tray.swatch(menu())->Option.map(Pair.first)).toEqual(Some(current().apex))
  })
  step("the center of the ring is behind the pen, on the line of the crossing", () => {
    let center = current().apex
    let crossed = crossing.contents->Option.getOrThrow(~message="the pen crossed no edge")
    let line = Rings.unit(Rings.sub(at.contents, center))
    let off = Math.abs(Rings.cross(line, Rings.sub(crossed, center)))
    expect(off).toBeLessThan(0.5)
    expect(Rings.dot(line, Rings.sub(crossed, center))).toBeGreaterThan(0.)
    expect(Rings.dist(center, crossed)).toBeLessThan(Rings.dist(center, at.contents))
  })
  step("the center of the ring is ahead of the pen, on the line of the crossing", () => {
    let center = current().apex
    let crossed = crossing.contents->Option.getOrThrow(~message="the pen crossed no edge")
    let line = Rings.unit(Rings.sub(at.contents, center))
    expect(Math.abs(Rings.cross(line, Rings.sub(crossed, center)))).toBeLessThan(0.5)
    expect(Rings.dist(center, crossed)).toBeGreaterThan(Rings.dist(center, at.contents))
  })
  step("the center of the ring moved the width of the band", () => {
    let before = centerBefore.contents->Option.getOrThrow(~message="the pen crossed no edge")
    expect(Rings.dist(current().apex, before)).toBeCloseTo(Rings.depth, ~digits=6)
  })
  step("a step to the right of the path raises the strength", () => {
    sets("strength")
    let ring = current()
    let crossed = crossing.contents->Option.getOrThrow(~message="the pen crossed no edge")
    let heading = Rings.unit(Rings.sub(at.contents, crossed))
    let right = Rings.add(at.contents, Rings.scale({x: -.heading.y, y: heading.x}, 5.))
    let strength = spot => Rings.share(Rings.valueAt(ring.base, ring.param, Rings.inRing(ring, spot).f, false))
    expect(strength(right)).toBeGreaterThan(strength(at.contents))
  })
  step("six hexagons are open around the pen", () => expect(Rings.dist(group().at, at.contents)).toBeLessThan(1.))
  let shownOf = name => Color.ofHex(Pad.shownColor(pad.contents, colorOf(name)))
  step("the center of the circle shows the color of the {string} well", name =>
    expect(Tray.swatch(menu())->Option.map(((spot, color)) => (spot, Color.hex(color)))).toEqual(
      Some((current().apex, Color.hex(shownOf(name)))),
    )
  )
  step("the selected color has the share of the strongest strength of the {string} well", name => {
    let (_, color) = Tray.swatch(menu())->Option.getOrThrow(~message="no ring is open")
    expect(Math.abs(Rings.share(color) -. Rings.share(shownOf(name)))).toBeLessThan(0.02)
  })
  step("the hexagon under the pen shows the color of the {string} well", name =>
    expect(Color.hex(group().color)).toBe(Color.hex(shownOf(name)))
  )
  step("the {string} well holds the color of that hexagon", name =>
    expect(well(name)->Option.flatMap(well => well.color)).toEqual(reached.contents->Option.map(Color.hex))
  )
  step("the six hexagons show {string}", text => {
    let top = group()
    let shown = Array.fromInitializer(~length=6, direction =>
      starts
      ->Array.find(((_, color)) => near(Rings.compassColor(top, direction), color))
      ->Option.mapOr("another color", ((name, _)) => name)
    )
    expect(shown->Array.join(", ")).toBe(text)
  })
  step("the ring shows no disc", () => expect(tools()).toEqual([]))
  step("the tools of the {string} well show {string}", (name, text) => {
    expect(menu().well).toBe(indexOf(name))
    expect(names(tools())).toBe(text)
  })
  step("no tools are open", () => expect(tools()).toEqual([]))
  // Each hexagon is one hop from the center, and no two share a direction.
  let glued = (spots: array<Tray.spot>, center: Tray.spot) => {
    expect(spots->Array.length > 0).toBe(true)
    spots->Array.forEach(spot => expect(Rings.dist(spot, center)).toBeCloseTo(Rings.hop, ~digits=6))
    let directions = spots->Array.map(spot => Rings.compassSector(Rings.sub(spot, center)))
    expect(Set.fromArray(directions)->Set.size).toBe(spots->Array.length)
  }
  step("the tools are hexagons glued around the hexagon under the pen", () => {
    let center = menu().origin
    expect(Rings.dist(center, at.contents)).toBeLessThan(1.)
    glued(tools()->Array.map(Pair.second), center)
  })
  step("the tools are hexagons glued around the middle of the {string} well", name => {
    let center = menu().origin
    expect(Rings.dist(center, middle(indexOf(name)))).toBeLessThan(1.)
    glued(tools()->Array.map(Pair.second), center)
  })
  step("{string} is glued to the hexagon under the pen", name => {
    let center = menu().origin
    expect(Rings.dist(center, at.contents)).toBeLessThan(1.)
    glued(tools()->Array.filter(((choice, _)) => choiceName(choice) == name)->Array.map(Pair.second), center)
  })
  step("the hexagons around the pen show {string}", text => {
    let shown = form()->Option.getOrThrow(~message="no tools are open")
    expect(
      switch Around.at(shown, at.contents) {
      | Some((Center, _)) => true
      | _ => false
      },
    ).toBe(true)
    glued(Around.places(shown)->Array.map(Pair.second), shown.center)
    expect(names(Around.places(shown))).toBe(text)
  })
  step("the tools are the mirror of the tools of a right hand", () => {
    let center = menu().origin
    let left = tools()
    let right = Tray.toolsAround(center, ~wet=pad.contents.wet, ~hand="right")->Around.places
    expect(left->Array.length).toBe(right->Array.length)
    left->Array.forEachWithIndex(((choice, spot), index) => {
      let (other, mirror) = right->Array.getUnsafe(index)
      expect(choice).toEqual(other)
      expect(spot.x -. center.x).toBeCloseTo(center.x -. mirror.x, ~digits=6)
      expect(spot.y).toBeCloseTo(mirror.y, ~digits=6)
    })
    expect(left->Array.some(((_, spot)) => Math.abs(spot.x -. center.x) > 1.)).toBe(true)
  })
  step("the {string} well holds the start color {string}", (name, start) =>
    expect(
      well(name)->Option.flatMap(well => well.color)->Option.mapOr(false, color => near(Color.ofHex(color), startOf(start))),
    ).toBe(true)
  )
  step("the hexagon at the top is lighter than the start color {string}", start =>
    expect(Rings.compassColor(group(), 0).l).toBeGreaterThan(startOf(start).l)
  )
  let lineBox = () =>
    Tray.lineOf(pad.contents.tray)
    ->Option.getOrThrow(~message="no line shows")
    ->Tray.lineBox(~window=pad.contents.window, ~hand=pad.contents.settings.hand, ~zoom=pad.contents.view.zoom)
  step("the line shows above the pen", () => {
    let box = lineBox()
    expect(box.y +. box.h).toBeCloseTo(at.contents.y -. Tray.lift, ~digits=6)
    expect(box.x < at.contents.x && at.contents.x < box.x +. box.w).toBe(true)
  })
  step("the line shows left of the pen", () => {
    let box = lineBox()
    expect(box.x +. box.w).toBeCloseTo(at.contents.x -. Tray.lift, ~digits=6)
    expect(box.y >= 0.).toBe(true)
  })
  step("the line shows right of the pen", () =>
    expect(lineBox().x).toBeCloseTo(at.contents.x +. Tray.lift, ~digits=6)
  )
  step("the {string} well shows {string}", (name, picture) =>
    expect(
      switch Tray.picture(well(name)) {
      | Dot => "a dot"
      | Square(_) => "a square"
      | Diagonal(_) => "a diagonal line"
      | Horizontal => "a horizontal line"
      },
    ).toBe(picture)
  )
  step("a width of {number} shows a line {number} px thick", (width, thick) =>
    expect(Tray.thickness(width)).toBeCloseTo(thick, ~digits=6)
  )
  step("a width of {number} is written {string}", (width, text) => expect(Tray.short(width)).toBe(text))
  step("the tools are {string}", text => expect(Tray.tools->Array.map(toolName)->Array.join(", ")).toBe(text))
  step("the tool {string} is in the last column of the tray", name =>
    expect(Tray.columnOf(toolOf(name))).toBe(Tray.cols - 1)
  )
  step("the sign of {string} is a circle of {number} dots", (tool, count: int) => {
    expect(Tray.signOf(toolOf(tool), ~picker=pad.contents.settings.picker)).toBe("dots")
    expect(Tray.dots).toBe(count)
  })
  step("the Picker cell shows the sign {string}", sign =>
    expect(Tray.signOf(Picker, ~picker=pad.contents.settings.picker)).toBe(sign)
  )
  step("the hexagons of the palettes show {string}", text =>
    expect(palettes()->Array.map(((palette, _)) => palette.sign)->Array.join(", ")).toBe(text)
  )
  step("the hexagons of the palettes are open", () => expect(palettes()->Array.length).toBe(Tray.palettes->Array.length))
  step("the hexagons of the palettes are closed", () => expect(palettes()).toEqual([]))
  step("the hexagons of the palettes are glued around the hexagon under the pen", () => {
    let shown = palettesForm()->Option.getOrThrow(~message="the hexagons of the palettes are closed")
    expect(Rings.dist(shown.center, at.contents)).toBeLessThan(1.)
    glued(palettes()->Array.map(Pair.second), shown.center)
  })
  // The view names the class of every hexagon of a choice after the look,
  // and pen.css fills that class with the background color of the tray
  // (--pen-tray-bg: the host's palette, or the panel).
  let looks = look => {
    expect(Tray.look).toBe(look)
    expect(penCss()).toContain(`.scribble .tray__${look} > polygon { fill: var(--pen-tray-bg);`)
  }
  step("the hexagons of the palettes have the look {string}", look => {
    expect(palettes()->Array.length > 0).toBe(true)
    looks(look)
  })
  step("the hexagons of the tools have the look {string}", look => {
    expect(tools()->Array.length > 0).toBe(true)
    looks(look)
  })
  step("the row of settings is closed", () => expect(pad.contents.panel).toBe(false))
  step("the row of settings holds {string}", text => {
    expect(pad.contents.panel).toBe(true)
    expect(
      Tray.extras(~wet=pad.contents.wet, ~themeSwitch=pad.contents.themeSwitch)
      ->Array.map(extraName)
      ->Array.join(", "),
    ).toBe(text)
  })
  step("the page is blank", () => expect(pad.contents.strokes->Array.length).toBe(0))
  step("the page shows a dot under the pen", () =>
    expect(pad.contents.live->Option.map(live => live.raw->Array.map(point => (point.x, point.y)))).toEqual(
      Some([(300., 400.)]),
    )
  )
  step("the page has one line, from the place of the press", () =>
    expect(line().raw->Array.map(point => (point.x, point.y))).toEqual([(300., 400.), (340., 400.)])
  )
  step("the page has one dot", () =>
    expect(
      switch line().line {
      | Some(Single(point)) => Some((point.x, point.y))
      | _ => None
      },
    ).toEqual(Some((300., 400.)))
  )
  step("the tray is at ({number},{number})", (x, y) => {
    let at = place()
    expect((at.x, at.y)).toEqual((x, y))
  })
  step("no well drew again", () => expect(drew->Array.reduce(0, (sum, count) => sum + count)).toBe(0))
  step("only the {string} well drew again", name =>
    expect(
      drew->Array.mapWithIndex((count, index) => count > 0 ? Some(index) : None)->Array.filterMap(index => index),
    ).toEqual([indexOf(name)])
  )
  step("the host heard the place ({number},{number}) once", (x, y) =>
    expect(
      host.heard
      ->Array.filter(json => Pad.readTray(Some(json))->Pair.second == Some({x, y}))
      ->Array.length,
    ).toBe(1)
  )
  step("the wells {number} to {number} hold a color and no brush", (from: int, to: int) =>
    expect(
      pad.contents.wells
      ->Array.slice(~start=from - 1, ~end=to)
      ->Array.every(well =>
        switch well {
        | Some({color: _, width: ?None}) => true
        | _ => false
        }
      ),
    ).toBe(true)
  )
  step("{number} wells are empty", (count: int) =>
    expect(pad.contents.wells->Array.filter(well => well == None)->Array.length).toBe(count)
  )
})
