open EpureVitest

// Steps for Colors.feature. The view is at the top left corner with zoom 1,
// so screen points and pad points are the same. The host keeps the settings
// as JSON, and records each change it hears.

let teacherFamily = 0
let teacherPalette = 1

given("a blank pad", ({step}) => {
  let host = Fixture.host()
  let pad = ref(Fixture.pad(host))
  let at = index =>
    switch pad.contents.strokes->Array.at(index) {
    | Some(one) => one
    | None => JsError.throwWithMessage("the pad has no stroke")
    }
  let last = () => at(-1)
  let first = () => at(0)
  let widthOf = stroke => Pad.widthOf(stroke, pad.contents.settings)
  let shown = (stroke: Pad.stroke, theme) => stroke.ink->Option.map(ink => Ink.shown(ink, ~theme, ~tokens=pad.contents.tokens))
  let drawsIn = (lane, text) => {
    pad.contents.sets({...pad.contents.settings, lane})
    Fixture.draws(pad.contents, Fixture.points(text))
  }
  // The host gives the pad these settings: the pad is made again from
  // them, and the host has heard nothing yet.
  let gives = (json: JSON.t) => {
    host.saved = Some(json)
    host.heard->Array.splice(~start=0, ~remove=host.heard->Array.length, ~insert=[])
    pad := Fixture.pad(host)
  }

  step("the pen draws through {string}", text => Fixture.draws(pad.contents, Fixture.points(text)))
  step("the pen drew through {string}", text => Fixture.draws(pad.contents, Fixture.points(text)))
  step("the pen draws in lane {number} through {string}", drawsIn)
  step("the pen drew in lane {number} through {string}", drawsIn)
  step("lane {number} takes the color {string}", (lane: int, color) =>
    pad.contents.sets({
      ...pad.contents.settings,
      colors: pad.contents.settings.colors->Array.mapWithIndex((one, index) => index == lane - 2 ? color : one),
    })
  )
  step("the host's color input is {string}", (design: string) => gives(Pad.json({"design": design})))
  step("the page gives the contrast color {string}", color =>
    pad.contents.tokens = {...pad.contents.tokens, contrast: Ink.readToken(color)}
  )
  step("the page gives the orange {string}", color =>
    pad.contents.tokens = {...pad.contents.tokens, orange: Ink.readToken(color)}
  )
  step("the pen chose place {number} of Teacher", (place: int) => {
    pad.contents.sets({...pad.contents.settings, palette: [teacherFamily, teacherPalette]})
    pad.contents.sets({
      ...pad.contents.settings,
      picked: Some({
        color: Color.ofHex("#121212ff"),
        cell: Some((teacherFamily, teacherPalette, place)),
        wash: false,
      }),
    })
  })
  let goesThrough = (slot: int) => {
    let center = switch pad.contents.menu {
    | Some(menu) => menu.center
    | None => JsError.throwWithMessage("the pad shows no rings")
    }
    let place =
      Array.fromInitializer(~length=Rings.lanes, index => index)
      ->Array.find(index => Rings.itemOf(Lanes, index, ~hand="right") == Some(Slot(slot)))
      ->Option.getOr(-1)
    let through = Rings.add(center, Rings.scale(Rings.laneDir(place), Rings.enter +. 40.))
    Fixture.penMoves(pad.contents, through.x, through.y)
    through
  }
  step("the pen goes through lane {number} and on", slot => ignore(goesThrough(slot)))
  step("the pen went through lane {number} and lifted", slot => {
    let at = goesThrough(slot)
    pad.contents.takes(Up(Fixture.pointer(~id=Fixture.pen, ~kind=Pen, ~x=at.x, ~y=at.y)))
  })
  step("the pen chose the paint tool", () =>
    pad.contents.sets({...pad.contents.settings, tool: "paint"})
  )
  step("the pen chose the eraser", () =>
    pad.contents.sets({...pad.contents.settings, tool: "eraser"})
  )
  step("the pad is made again from what the host saved", () => pad := Fixture.pad(host))
  step("the host's saved lane is {number}", (lane: float) => gives(Pad.json({"lane": lane})))
  step("the host's saved Compass color is {string}", text => gives(Pad.json({"picked": text})))
  step("the pen holds still at ({number},{number})", (x, y) =>
    Fixture.penHolds(pad.contents, x, y, ~lifts=false)
  )
  step("the pen holds still at ({number},{number}) and lifts", (x, y) =>
    Fixture.penHolds(pad.contents, x, y, ~lifts=true)
  )
  step("the pen held still at ({number},{number})", (x, y) =>
    Fixture.penHolds(pad.contents, x, y, ~lifts=false)
  )
  step(
    "the pen moves from ({number},{number}) to ({number},{number}) and stays down for a third of a second",
    (x0, y0, x1, y1) => Fixture.penMovesThenHeld(pad.contents, (x0, y0), (x1, y1)),
  )
  step("one finger holds still at ({number},{number})", (x, y) =>
    Fixture.holds(pad.contents, x, y, ~lifts=false)
  )
  step("I set the width to {number}", width =>
    pad.contents.sets({...pad.contents.settings, width})
  )
  step("the host's free colors are {string}", text =>
    gives(Pad.json({"colors": text->String.split(" ")}))
  )
  step("the host's settings hold no colors", () => gives(Pad.json({"smoothing": 0.05})))
  step("the host's settings hold the colors {string}", text => gives(Pad.json({"colors": text})))

  step("the last stroke is in lane {number}", (lane: int) =>
    expect(
      switch last().ink {
      | Some(Lane({lane})) => lane
      | _ => -1
      },
    ).toBe(lane)
  )
  step("the tool is {string}", tool => expect(pad.contents.settings.tool).toBe(tool))
  step("the pad has no Compass color", () => expect(pad.contents.settings.picked).toBe(None))
  step("the pad shows no rings", () => expect(pad.contents.menu == None).toBe(true))
  step("the rings are around ({number},{number})", (x, y) =>
    expect(pad.contents.menu->Option.map(menu => (menu.center.x, menu.center.y))).toEqual(Some((x, y)))
  )
  step("the pad has no stroke", () => expect(pad.contents.strokes->Array.length).toBe(0))
  step("the host heard the width {number}", width =>
    expect(host.heard->Array.at(-1)->Option.map(json => Pad.read(json).width)).toEqual(Some(width))
  )
  step("the free colors read {string}", text =>
    expect(pad.contents.settings.colors->Array.join(" ")).toBe(text)
  )
  step("the first stroke is {number} wide", width => expect(widthOf(first())).toBe(width))
  step("the last stroke is {number} wide", width => expect(widthOf(last())).toBe(width))
  step("the first stroke shows {string}", color =>
    expect(shown(first(), pad.contents.theme)).toEqual(Some(color))
  )
  step("the last stroke shows {string}", color =>
    expect(shown(last(), pad.contents.theme)).toEqual(Some(color))
  )
  step("the last stroke shows {string} on a light page", color =>
    expect(shown(last(), "light")).toEqual(Some(color))
  )
  step("the last stroke shows {string} on a dark page", color =>
    expect(shown(last(), "dark")).toEqual(Some(color))
  )
  step("the last stroke stores {string}", color =>
    expect(last().ink->Option.map(ink => Ink.shown(ink, ~theme="light"))).toEqual(Some(color))
  )
  step("the fifth color of the ring is {string}", color =>
    expect(Pad.context(pad.contents).colors[4]->Option.map(Color.hex)).toEqual(Some(color))
  )
  step("a deeper level is open", () =>
    expect(
      switch pad.contents.menu {
      | Some({stack: NoStack}) | None => false
      | Some(_) => true
      },
    ).toBe(true)
  )
})
