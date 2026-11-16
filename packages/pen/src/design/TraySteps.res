open EpureVitest

// Steps for Tray.feature. The tray takes its own pointer events, in window
// pixels, with the cell they started on. The timers of the view are counted
// here: a hold comes after `Tray.holdOf` ms, and undo repeats each
// `Tray.again` ms.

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
  | "form" => Form
  | "water" => Water
  | "drop" => Drop
  | _ => JsError.throwWithMessage(`no switch named ${name}`)
  }

let extraName = (extra: Tray.extra) =>
  switch extra {
  | Hand => "hand"
  | Theme => "theme"
  | Form => "form"
  | Water => "water"
  | Drop => "drop"
  }

let optName = (opt: Tray.opt) =>
  switch opt {
  | PressureOn => "pressure on"
  | PressureOff => "pressure off"
  | Keep => "keep"
  | Clean => "clean"
  | Refill => "refill"
  }

let finger = 20

given("a blank pad with its first tray", ({step}) => {
  let host = Fixture.host()
  let wet = ref(false)
  let themed = ref(false)
  let make = () =>
    Pad.make(
      ~settings=?host.saved,
      ~onSettings=json => {
        host.saved = Some(json)
        host.heard->Array.push(json)
      },
      ~onTheme=?(themed.contents ? Some(_ => ()) : None),
      ~wet=wet.contents,
    )
  let pad = ref(make())
  let first = Tray.first()
  // Where the pointer on the tray is, and where it went down.
  let at: ref<Tray.spot> = ref({Gesture.x: 0., y: 0.})
  let press: ref<Tray.spot> = ref({Gesture.x: 0., y: 0.})
  let discAt: ref<Tray.spot> = ref({Gesture.x: 0., y: 0.})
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
  let pointer = (~id, ~kind, spot: Tray.spot): Tray.pointer => {id, kind, x: spot.x, y: spot.y}
  let down = (~id=Fixture.pen, ~kind=Gesture.Pen, cell: Tray.cell, spot: Tray.spot) => {
    at := spot
    press := spot
    pad.contents.trays(Down(pointer(~id, ~kind, spot), cell))
  }
  let moves = (~id=Fixture.pen, ~kind=Gesture.Pen, spot: Tray.spot) => {
    at := spot
    pad.contents.trays(Move(pointer(~id, ~kind, spot)))
  }
  let lifts = (~id=Fixture.pen, ~kind=Gesture.Pen) =>
    pad.contents.trays(Up(pointer(~id, ~kind, at.contents)))
  let taps = (cell, spot) => {
    down(cell, spot)
    lifts()
  }
  // The pointer stays on a cell for some ms, with the timers of the view, then lifts.
  let stays = (~id=Fixture.pen, ~kind=Gesture.Pen, cell: Tray.cell, spot, ms: float, ~lift=true) => {
    down(~id, ~kind, cell, spot)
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
  let ring = () =>
    switch menu().phase {
    | Coloring({rings}) => rings
    | _ => JsError.throwWithMessage("the ring shows no color")
    }
  let drags = (~id, ~kind, cell, from: Tray.spot, dx, dy) => {
    down(~id, ~kind, cell, from)
    [0.25, 0.5, 0.75, 1.]->Array.forEach(t => moves(~id, ~kind, {x: from.x +. dx *. t, y: from.y +. dy *. t}))
    lifts(~id, ~kind)
  }
  let well = name => Pad.wellOf(pad.contents, indexOf(name))
  let gives = (name, change: Tray.well => Tray.well) =>
    pad.contents.wells->Array.setUnsafe(indexOf(name), Some(change(well(name)->Option.getOr({}))))
  let line = () => Fixture.only(pad.contents)
  let draws = count =>
    for index in 1 to count {
      let y = 300. +. Int.toFloat(index) *. 40.
      Fixture.draws(pad.contents, Fixture.points(`100,${Float.toString(y)} 160,${Float.toString(y)} 220,${Float.toString(y)}`))
    }
  let moveTo = (name: string) => {
    let disc = (choice: Tray.choice) =>
      switch menu().discs->Array.find(((one, _)) => one == choice) {
      | Some((_, spot)) => spot
      | None => JsError.throwWithMessage("the ring has no such disc")
      }
    let spot = switch name {
    | "Clear" => disc(Clear)
    | "Line" => disc(Line)
    | "More" => disc(More)
    | _ =>
      switch menu().phase {
      | Choosing({center}) => {
          let opt =
            [Tray.PressureOn, PressureOff, Keep, Clean, Refill]
            ->Array.find(opt => optName(opt) == name)
            ->Option.getOrThrow(~message=`no option named ${name}`)
          let direction = Tray.directionOf(opt, ~hand=pad.contents.settings.hand)
          Rings.add(center, Rings.scale(Rings.compassDir(direction), Rings.hop))
        }
      | _ => JsError.throwWithMessage("More is not open")
      }
    }
    discAt := spot
    moves(spot)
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
  let tapsTool = name => taps(Tool(toolOf(name)), place())
  step("the pen taps the tool {string}", tapsTool)
  step("the pen tapped the tool {string}", tapsTool)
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
  step("the pen lifts", () => lifts())
  step("the pen lifted", () => lifts())
  step("the pen moves a quarter turn along the band", () => {
    let first = ring()->Array.getUnsafe(0)
    let dir = Rings.turned(first.dir, Math.Constants.pi /. 2.)
    moves(Rings.add(first.apex, Rings.scale(dir, Rings.apexBack +. Rings.depth /. 2.)))
  })
  step("the pen moves out of the band, away from the circle", () => {
    let {origin, way} = menu()
    moves({x: origin.x, y: origin.y -. way *. (Rings.depth /. 2. +. 10.)})
  })
  step("the pen moves into the circle, beside the discs", () => {
    let first = ring()->Array.getUnsafe(0)
    moves({x: first.apex.x, y: first.apex.y +. menu().way *. 30.})
  })
  step("the pen moves back to where it touched the well", () => moves(press.contents))
  step("the pen moves to {string}", moveTo)
  step("the pen moved to {string}", moveTo)
  step("the pen moves up {number} px", distance => moves({x: at.contents.x, y: at.contents.y -. distance}))
  step("the pen moves down {number} px", distance => moves({x: at.contents.x, y: at.contents.y +. distance}))
  step("the pen moves left {number} px", distance => moves({x: at.contents.x -. distance, y: at.contents.y}))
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
  step("the picker is {string}", picker => expect(pad.contents.settings.picker).toBe(picker))
  step("the hand is {string}", hand => expect(pad.contents.settings.hand).toBe(hand))
  step("the form is {string}", form => expect(pad.contents.settings.form).toBe(form))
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
  step("the {string} well is empty", name => expect(well(name)).toEqual(None))
  step("the {string} well keeps what it held", name =>
    expect(well(name)).toEqual(first->Array.getUnsafe(indexOf(name)))
  )
  step("the {string} well holds another hue", name => {
    let hue = color => Color.ofHex(Pad.shownColor(pad.contents, color)).h
    let now = well(name)->Option.flatMap(well => well.color)->Option.getOr("")
    expect(Math.abs(hue(now) -. hue(colorOf(name))) > 20.).toBe(true)
  })
  step("the {string} well has the pressure {string}", (name, state) =>
    expect(well(name)->Option.flatMap(well => well.pressure)).toEqual(Some(state == "on"))
  )
  step("the {string} well has no pressure", name =>
    expect(well(name)->Option.flatMap(well => well.pressure)).toEqual(None)
  )
  step("the {string} well has the outline", name => expect(Pad.hasWell(pad.contents, indexOf(name))).toBe(true))
  step("the {string} well has no outline", name => expect(Pad.hasWell(pad.contents, indexOf(name))).toBe(false))
  step("the line has the color of the {string} well", name =>
    expect(Ink.opaque(Look.colorOf(line(), ~theme=pad.contents.theme, ~tokens=pad.contents.tokens))).toBe(
      Ink.opaque(Pad.shownColor(pad.contents, colorOf(name))),
    )
  )
  step("the line has the width {number} at {number}%", (width, percent) =>
  {
    expect(Pad.widthOf(line(), pad.contents.settings)).toBe(width)
    // The ink keeps its opacity in one byte.
    expect(Look.opacityOf(line(), ~theme=pad.contents.theme)).toBeCloseTo(percent /. 100., ~digits=2)
  })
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
  step("no ring is open", () => expect(Tray.menuOf(pad.contents.tray) == None).toBe(true))
  step("the pen is in the middle of the band of hues", () =>
    expect(Rings.inRing(ring()->Array.getUnsafe(0), at.contents).forward).toBeCloseTo(Rings.depth /. 2., ~digits=6)
  )
  step("the band shows the color of the {string} well under the pen", name => {
    let first = ring()->Array.getUnsafe(0)
    let under = Rings.valueAt(first.base, first.param, Rings.inRing(first, at.contents).f, 0, false)
    expect(Color.hex(under)).toBe(Color.hex(Color.ofHex(Pad.shownColor(pad.contents, colorOf(name)))))
  })
  step("the center of the circle is {string} the pen", side => {
    let first = ring()->Array.getUnsafe(0)
    expect(first.apex.y > at.contents.y ? "under" : "above").toBe(side)
  })
  step("the ring of strength is open", () =>
    expect(ring()->Array.map(ring => Rings.paramName(ring.param))).toEqual(["hue", "strength"])
  )
  step("the line shows at the place of {string}", _ =>
    expect(
      switch menu().phase {
      | Lining({at}) => Some(at)
      | _ => None
      },
    ).toEqual(Some(discAt.contents))
  )
  step("the options show around a point {number} px ahead of the pen", distance =>
    expect(
      switch menu().phase {
      | Choosing({center}) => Rings.dist(center, at.contents)
      | _ => -1.
      },
    ).toBeCloseTo(distance, ~digits=6)
  )
  step("the options of More are {string}", text =>
    expect(Tray.options(~wet=pad.contents.wet)->Array.map(optName)->Array.join(", ")).toBe(text)
  )
  step("the {string} well shows {string}", (name, picture) =>
    expect(
      switch Tray.picture(well(name)) {
      | Dot => "a dot"
      | Square(_) => "a square"
      | Diagonal => "a diagonal line"
      | Horizontal(_) => "a horizontal line"
      },
    ).toBe(picture)
  )
  step("a width of {number} shows a line {number} px thick", (width, thick) =>
    expect(Tray.thickness(width)).toBeCloseTo(thick, ~digits=6)
  )
  step("a width of {number} is written {string}", (width, text) => expect(Tray.short(width)).toBe(text))
  step("the tools are {string}", text => expect(Tray.tools->Array.map(toolName)->Array.join(", ")).toBe(text))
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
  step("More is at the left of Line, and Clear at its right", () => {
    let x = (choice: Tray.choice) =>
      menu().discs->Array.find(((one, _)) => one == choice)->Option.mapOr(0., ((_, spot)) => spot.x)
    expect(x(More) < x(Line) && x(Line) < x(Clear)).toBe(true)
  })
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
