open EpureVitest

// Steps for Board.feature. The pad starts under the Board, in a window of
// 1024 by 768. The tray takes its own pointer events, in window pixels, with
// the cell they started on. A point of the board is given from its top left
// corner. A stroke of the pen moves in steps of 2 px, and a drag of a finger
// in four steps.

let names = [("text", 0), ("accent", 1), ("red", 2), ("blue", 3), ("amber", 4)]

let indexOf = (name: string) =>
  switch names->Array.find(((one, _)) => one == name) {
  | Some((_, index)) => index
  | None => JsError.throwWithMessage(`no well named ${name}`)
  }

let toolOf = (name: string): Tray.tool =>
  switch name {
  | "eraser" => Eraser
  | "picker" => Picker
  | _ => JsError.throwWithMessage(`no tool named ${name}`)
  }

let finger = 20

/** The distance of two colors in Oklab. */
let apart = (a: Color.t, b: Color.t) => {
  let lab = (color: Color.t) => (
    color.c *. Math.cos(color.h *. Math.Constants.pi /. 180.),
    color.c *. Math.sin(color.h *. Math.Constants.pi /. 180.),
  )
  let (aa, ab) = lab(a)
  let (ba, bb) = lab(b)
  Math.sqrt((a.l -. b.l) ** 2. +. (aa -. ba) ** 2. +. (ab -. bb) ** 2.)
}

given("a blank pad with a board of paint", ({step}) => {
  let host = Fixture.host()
  host.saved = Some(Pad.saving({...Ink.defaults, picker: "B"}, Tray.first(), None))
  let make = () => {
    let pad = Pad.make(~settings=?host.saved, ~onSettings=json => {
      host.saved = Some(json)
      host.heard->Array.push(json)
    })
    pad.fits({width: 1024., height: 768.})
    pad
  }
  let pad = ref(make())
  let drew = Array.make(~length=Tray.wells, 0)
  let boardDrew = ref(0)

  let place = (): Tray.spot => {
    let {x, y} = Pad.trayPlace(pad.contents)
    {x, y}
  }
  let wellMiddle = (index): Tray.spot =>
    Tray.middleOf(~column=mod(index, Tray.cols), ~row=index / Tray.cols, ~place=place(), ~hand=pad.contents.settings.hand)
  let toolMiddle = name =>
    Tray.middleOf(~column=Tray.columnOf(toolOf(name)), ~row=Tray.rows, ~place=place(), ~hand=pad.contents.settings.hand)
  let onBoard = (x, y): Tray.spot => {
    let corner = Tray.boardAt(~place=place(), ~hand=pad.contents.settings.hand)
    {x: corner.x +. x, y: corner.y +. y}
  }
  let now = ref(0.)
  let at: ref<Tray.spot> = ref({Gesture.x: 0., y: 0.})
  let pointer = (~id, ~kind, spot: Tray.spot): Tray.pointer => {id, kind, x: spot.x, y: spot.y, t: now.contents}
  let down = (~id=Fixture.pen, ~kind=Gesture.Pen, cell: Tray.cell, spot: Tray.spot) => {
    now := now.contents +. 1000.
    at := spot
    pad.contents.trays(Down(pointer(~id, ~kind, spot), cell))
  }
  let moves = (~id=Fixture.pen, ~kind=Gesture.Pen, spot: Tray.spot) => {
    at := spot
    pad.contents.trays(Move(pointer(~id, ~kind, spot)))
  }
  let lifts = (~id=Fixture.pen, ~kind=Gesture.Pen) => pad.contents.trays(Up(pointer(~id, ~kind, at.contents)))
  let taps = (~id=Fixture.pen, ~kind=Gesture.Pen, cell, spot) => {
    down(~id, ~kind, cell, spot)
    lifts(~id, ~kind)
  }
  let goes = (~id=Fixture.pen, ~kind=Gesture.Pen, cell, from: Tray.spot, to: Tray.spot) => {
    down(~id, ~kind, cell, from)
    let count = kind == Touch ? 4 : Math.Int.max(1, Math.ceil(Rings.dist(from, to) /. 2.)->Float.toInt)
    for index in 1 to count {
      moves(~id, ~kind, Rings.add(from, Rings.scale(Rings.sub(to, from), Int.toFloat(index) /. Int.toFloat(count))))
    }
    lifts(~id, ~kind)
  }

  let tapsWell = name => taps(Well(indexOf(name)), wellMiddle(indexOf(name)))
  let tapsTool = name => taps(Tool(toolOf(name)), toolMiddle(name))
  let tapsPalette = sign =>
    switch Tray.palettesOf(pad.contents.tray, ~hand=pad.contents.settings.hand)
    ->Option.mapOr([], Around.places)
    ->Array.find(((palette, _)) => palette.sign == sign) {
    | Some((palette, spot)) => taps(Palette(palette.picker), spot)
    | None => JsError.throwWithMessage(`no hexagon of the palette ${sign} is open`)
    }
  let chooses = sign => {
    tapsTool("picker")
    tapsPalette(sign)
  }
  let lays = (name, x, y) => {
    tapsWell(name)
    taps(Board, onBoard(x, y))
  }
  let strokes = (x0, y0, x1, y1) => goes(Board, onBoard(x0, y0), onBoard(x1, y1))
  let paintAt = (x, y) => Board.at(pad.contents.board, {x, y})
  let shownOf = name => Ink.opaque(Pad.shownColor(pad.contents, Tray.first()->Array.getUnsafe(indexOf(name))->Option.flatMap(well => well.color)->Option.getOr("")))

  step("the picker shows the Ring", () => pad.contents.sets({...pad.contents.settings, picker: "R"}))
  step("the pen tapped the tool {string}", tapsTool)
  step("the pen tapped the {string} well", tapsWell)
  step("the pen taps the palette {string}", tapsPalette)
  step("the pen chooses the palette {string}", chooses)
  step("the pen chose the palette {string}", chooses)
  step("the pen laid the {string} well at ({number},{number}) on the board", lays)
  step("the pen taps the board at ({number},{number})", (x, y) => taps(Board, onBoard(x, y)))
  step("the pen strokes the board from ({number},{number}) to ({number},{number})", strokes)
  step("the pen holds the {string} well", name => {
    down(Well(indexOf(name)), wellMiddle(indexOf(name)))
    pad.contents.trays(Held(Fixture.pen))
  })
  step("the tray is at ({number},{number}) in a window of {number} by {number}", (x, y, width, height) => {
    pad.contents.fits({width, height})
    pad.contents.trayAt = Some({x, y})
  })
  step("a finger drags from the {string} well by ({number},{number})", (name, dx, dy) => {
    let from = wellMiddle(indexOf(name))
    goes(~id=finger, ~kind=Touch, Well(indexOf(name)), from, {x: from.x +. dx, y: from.y +. dy})
  })
  step("a finger drags from the board by ({number},{number})", (dx, dy) => {
    let from = onBoard(144., 72.)
    goes(~id=finger, ~kind=Touch, Board, from, {x: from.x +. dx, y: from.y +. dy})
  })
  step("one finger taps the page", () => Fixture.taps(pad.contents, 300., 600.))
  step("the host loads the pad again from its settings", () => pad := make())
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
  step("the board is watched", () => {
    let seen = ref(false)
    let read = ref(0)
    Tilia.observe(() => {
      read := pad.contents.painted
      if seen.contents {
        boardDrew := boardDrew.contents + 1
      }
      seen := true
    })->ignore
  })

  step("the board shows", () => expect(Pad.boardShows(pad.contents)).toBe(true))
  step("the board is hidden", () => expect(Pad.boardShows(pad.contents)).toBe(false))
  step("the board holds the color of the {string} well at ({number},{number})", (name, x, y) =>
    expect(paintAt(x, y)->Option.map(color => Ink.opaque(Color.hex(color)))).toEqual(Some(shownOf(name)))
  )
  step("the board is empty at ({number},{number})", (x, y) => expect(paintAt(x, y)).toEqual(None))
  step("the board at ({number},{number}) holds a mix of the {string} and the {string} wells", (x, y, one, other) => {
    let mixed = paintAt(x, y)->Option.getOrThrow(~message="the board holds no paint there")
    let a = Color.ofHex(shownOf(one))
    let b = Color.ofHex(shownOf(other))
    let far = apart(a, b)
    expect((apart(mixed, a) > 0.02 && apart(mixed, a) < far, apart(mixed, b) > 0.02 && apart(mixed, b) < far)).toEqual((
      true,
      true,
    ))
  })
  step("the pen has the color of the {string} well", name =>
    expect(Ink.opaque(Pad.shownColor(pad.contents, Pad.penColor(pad.contents)))).toBe(shownOf(name))
  )
  step("the pen has the color that the board holds at ({number},{number})", (x, y) =>
    expect(Some(Ink.opaque(Pad.shownColor(pad.contents, Pad.penColor(pad.contents))))).toEqual(
      paintAt(x, y)->Option.map(color => Ink.opaque(Color.hex(color))),
    )
  )
  step("the board is {number} by {number} px, above the wells", (width, height) => {
    let corner = Tray.boardAt(~place=place(), ~hand=pad.contents.settings.hand)
    let first = wellMiddle(0)
    expect((Board.width, Board.height)).toEqual((width, height))
    expect((corner.x, corner.y +. height)).toEqual((first.x -. Tray.side /. 2., first.y -. Tray.side /. 2.))
    expect(Board.width).toBe(Tray.side *. Int.toFloat(Tray.cols))
  })
  step("the tray is at ({number},{number})", (x, y) => {
    let at = place()
    expect((at.x, at.y)).toEqual((x, y))
  })
  step("the ring of hues of the {string} well is open", name =>
    expect(
      switch Tray.menuOf(pad.contents.tray) {
      | Some({well, phase: Coloring({ring: {param: H}})}) => Some(well)
      | _ => None
      },
    ).toEqual(Some(indexOf(name)))
  )
  step("the page is blank", () => expect(pad.contents.strokes->Array.length).toBe(0))
  step("no well drew again", () => expect(drew->Array.reduce(0, (sum, count) => sum + count)).toBe(0))
  step("the board did not draw again", () => expect(boardDrew.contents).toBe(0))
})
