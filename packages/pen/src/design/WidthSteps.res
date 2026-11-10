open EpureVitest

// Steps for Width.feature. The view is at the top left corner with zoom 1,
// so screen points and pad points are the same.

given("a blank pad", ({step}) => {
  let host = Fixture.host()
  let pad = Fixture.pad(host)
  let at = ref((0., 0.))
  let moves = (x, y) => {
    at := (x, y)
    Fixture.penMoves(pad, x, y)
  }

  step("I set the width to {number}", width => pad.sets({...pad.settings, width}))
  step("the pen held still at ({number},{number})", (x, y) => {
    at := (x, y)
    Fixture.penHolds(pad, x, y, ~lifts=false)
  })
  step("the pen went into the width cell", () => {
    let center = switch pad.menu {
    | Some(menu) => menu.center
    | None => JsError.throwWithMessage("the pad shows no rings")
    }
    let lane =
      Array.fromInitializer(~length=Rings.lanes, index => index)
      ->Array.find(index => Rings.itemOf(Lanes, index, ~hand="right") == Some(Width))
      ->Option.getOrThrow
    let inside = Rings.add(center, Rings.scale(Rings.laneDir(lane), (Rings.wedgeInner +. Rings.wedgeOuter) /. 2.))
    moves(inside.x, inside.y)
  })
  step("the pen moves up {number} px", distance => {
    let (x, y) = at.contents
    moves(x, y -. distance)
  })
  step("the pen moves down {number} px", distance => {
    let (x, y) = at.contents
    moves(x, y +. distance)
  })
  step("the pen lifts", () => {
    let (x, y) = at.contents
    pad.takes(Up(Fixture.pointer(~id=Fixture.pen, ~kind=Pen, ~x, ~y)))
  })

  step("the width shows {number}", width =>
    expect(pad.menu->Option.flatMap(menu => menu.widthValue)).toEqual(Some(width))
  )
  step("the host heard the width {number}", width =>
    expect(host.heard->Array.at(-1)->Option.map(json => Pad.read(json).width)).toEqual(Some(width))
  )
})
