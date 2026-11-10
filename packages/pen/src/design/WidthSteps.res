open EpureVitest

// Steps for Width.feature. The view is at the top left corner with zoom 1,
// so screen points and pad points are the same. Every choice goes through
// the rings: the pen holds still, moves into a cell and lifts.

let teacher = [0, 1]
let held = (300., 300.)

given("a blank pad", ({step}) => {
  let host = Fixture.host()
  let pad = ref(Fixture.pad(host))
  let at = ref(held)
  let moves = (x, y) => {
    at := (x, y)
    Fixture.penMoves(pad.contents, x, y)
  }
  let lifts = () => {
    let (x, y) = at.contents
    pad.contents.takes(Up(Fixture.pointer(~id=Fixture.pen, ~kind=Pen, ~x, ~y)))
  }
  let menu = () =>
    switch pad.contents.menu {
    | Some(menu) => menu
    | None => JsError.throwWithMessage("the pad shows no rings")
    }
  let holds = () => {
    let (x, y) = held
    at := held
    Fixture.penHolds(pad.contents, x, y, ~lifts=false)
  }
  // The pen moves into the cell of the first ring that holds this item.
  let into = (item: Rings.item) => {
    let {center, page} = menu()
    let lane =
      Array.fromInitializer(~length=Rings.lanes, index => index)
      ->Array.find(index => Rings.itemOf(page, index, ~hand="right") == Some(item))
      ->Option.getOrThrow(~message="the first ring has no such cell")
    let inside = Rings.add(center, Rings.scale(Rings.laneDir(lane), (Rings.wedgeInner +. Rings.wedgeOuter) /. 2.))
    moves(inside.x, inside.y)
  }
  let chooses = item => {
    holds()
    into(item)
    lifts()
  }
  let widthMoves = (dx, dy) => {
    holds()
    into(Width)
    let (x, y) = at.contents
    moves(x +. dx, y +. dy)
    lifts()
  }
  let erases = () => {
    holds()
    into(More)
    let {center, page} = menu()
    let cell =
      Array.fromInitializer(~length=6, index => index)
      ->Array.find(index => Rings.itemOf(page, index, ~hand="right") == Some(Tool(Eraser)))
      ->Option.getOrThrow(~message="the tools have no eraser")
    let inside = Rings.add(center, Rings.scale(Rings.compassDir(cell), Rings.hop))
    moves(inside.x, inside.y)
    lifts()
  }
  let saved = () =>
    switch host.saved {
    | Some(JSON.Object(fields)) => fields
    | _ => Dict.make()
    }
  // The host gives the pad these settings: the pad is made again from them.
  let gives = (fields: dict<JSON.t>) => {
    host.saved = Some(JSON.Object(fields))
    pad := Fixture.pad(host)
  }

  step("I set the width to {number}", width => pad.contents.sets({...pad.contents.settings, width}))
  step("the host's color input is {string}", (design: string) => {
    let fields = saved()
    fields->Dict.set("design", JSON.String(design))
    gives(fields)
  })
  step("the host's settings give {string} the width {string}", (key, width: string) => {
    let fields = saved()
    let tip = JSON.Object(Dict.fromArray([("width", JSON.String(width)), ("opacity", JSON.Number(1.))]))
    fields->Dict.set("tips", JSON.Object(Dict.fromArray([(key, tip)])))
    gives(fields)
  })
  step("the pad was made again from the host's settings", () => pad := Fixture.pad(host))
  step("the palette is Teacher", () => pad.contents.sets({...pad.contents.settings, palette: teacher}))
  step("the pen chose lane {number}", (slot: int) => chooses(Slot(slot)))
  step("the pen chooses lane {number}", (slot: int) => chooses(Slot(slot)))
  step("the pen chose place {number} of Teacher", (place: int) => chooses(Hue(place)))
  step("the pen chooses place {number} of Teacher", (place: int) => chooses(Hue(place)))
  step("the pen chose the eraser", erases)
  step("the pen moved the width up {number} px", distance => widthMoves(0., -.distance))
  step("the pen moves the width up {number} px", distance => widthMoves(0., -.distance))
  step("the pen moved the opacity left {number} px", distance => widthMoves(-.distance, 0.))
  step("the pen draws through {string}", text => Fixture.draws(pad.contents, Fixture.points(text)))
  step("the pen held still at ({number},{number})", (x, y) => {
    at := (x, y)
    Fixture.penHolds(pad.contents, x, y, ~lifts=false)
  })
  step("the pen went into the width cell", () => into(Width))
  step("the pen goes into the width cell", () => {
    holds()
    into(Width)
  })
  step("the pen moves up {number} px", distance => {
    let (x, y) = at.contents
    moves(x, y -. distance)
  })
  step("the pen moves down {number} px", distance => {
    let (x, y) = at.contents
    moves(x, y +. distance)
  })
  step("the pen lifts", lifts)

  step("the width shows {number}", width =>
    expect(pad.contents.menu->Option.flatMap(menu => menu.widthValue)).toEqual(Some(width))
  )
  step("the width line passes through {number} points", (count: int) =>
    expect(
      switch pad.contents.menu {
      | Some({entered: Some(InWidth({trail}))}) => trail->Array.length
      | _ => 0
      },
    ).toBe(count)
  )
  step("the pad has no stroke", () => expect(pad.contents.strokes->Array.length).toBe(0))
  step("the width is {number}", width => expect(pad.contents.settings.width).toBe(width))
  step("the opacity is {number}", opacity => expect(pad.contents.settings.opacity).toBe(opacity))
  step("the last stroke is {number} wide", width =>
    switch pad.contents.strokes->Array.at(-1) {
    | Some(stroke) => expect(Pad.widthOf(stroke, pad.contents.settings)).toBe(width)
    | None => JsError.throwWithMessage("the pad has no stroke")
    }
  )
  step("the host heard the width {number}", width =>
    expect(host.heard->Array.at(-1)->Option.map(json => Pad.read(json).width)).toEqual(Some(width))
  )
  step("the host heard the width {number} for {string}", (width, key) =>
    expect(
      host.heard->Array.at(-1)->Option.flatMap(json => Pad.read(json).tips->Dict.get(key))->Option.map(tip => tip.width),
    ).toEqual(Some(width))
  )
})
