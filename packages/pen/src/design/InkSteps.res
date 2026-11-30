open EpureVitest

// Steps for Ink.feature. The pad's view is at the top left corner with zoom
// 1, so screen points and pad points are the same. The shapes are drawn
// with a raw point at least every unit, as a pen at 240 Hz gives them.

given("a blank pad", ({step}) => {
  let host = Fixture.host()
  let pad = ref(Fixture.pad(host))
  let setting = (name, value: string) => {
    let settings = pad.contents.settings
    let number = () => value->Float.fromString->Option.getOrThrow
    pad.contents.sets(
      switch name {
      | "smoothing" => {...settings, smoothing: number()}
      | "corners" => {...settings, corners: number()}
      | "width" => {...settings, width: number()}
      | "pressure" => {...settings, pressure: value == "on"}
      | "normal" => {...settings, normal: number()}
      | _ => JsError.throwWithMessage(`no setting ${name}`)
      },
    )
  }
  let stroke = () =>
    switch pad.contents.strokes->Array.at(-1) {
    | Some(one) => one
    | None => JsError.throwWithMessage("the pad has no stroke")
    }
  let fitted = () => stroke().raw->Ink.fit(pad.contents.settings)
  // Many points along the fitted line, to measure it.
  let dense = () =>
    switch fitted() {
    | Dot(one) => [one]
    | Curves({curves}) =>
      curves->Array.flatMap(c => Array.fromInitializer(~length=33, index => Ink.bezier(c, Int.toFloat(index) /. 32.)))
    }
  let draws = points => Fixture.draws(pad.contents, points)
  let line = (long, bump) =>
    Array.fromInitializer(~length=201, index => {
      let x = long *. Int.toFloat(index) /. 200.
      let y = bump *. Math.max(0., 1. -. Math.abs(x -. long /. 2.) /. (long /. 40.))
      ({x, y, p: 1.}: Ink.point)
    })
  let bump = ref(0.)

  step("the setting {string} is {number}", (name, value: float) => setting(name, value->Float.toString))
  step("the setting {string} changes to {number}", (name, value: float) =>
    setting(name, value->Float.toString)
  )
  step("the setting {string} is on", name => setting(name, "on"))
  step("the setting {string} is off", name => setting(name, "off"))

  step("the pen draws through {string}", text => draws(Fixture.points(text)))
  step("the pen drew through {string}", text => draws(Fixture.points(text)))
  step(
    "the pen draws through ({number},{number}) at pressure {number} and ({number},{number}) at pressure {number}",
    (x0, y0, p0, x1, y1, p1) => draws([{x: x0, y: y0, p: p0}, {x: x1, y: y1, p: p1}]),
  )
  step("the pen writes through {string} without lifting", text =>
    Fixture.points(text)->Array.forEachWithIndex((point, index) => {
      let at = Fixture.pointer(~id=Fixture.pen, ~kind=Pen, ~x=point.x, ~y=point.y)
      pad.contents.takes(index == 0 ? Down(at) : Move(at))
    })
  )
  let drawsLine = (long, height) => {
    bump := long /. 2.
    draws(line(long, height))
  }
  step("the pen draws a line {number} long with a bump of {number} in its middle", drawsLine)
  step("the pen drew a line {number} long with a bump of {number} in its middle", drawsLine)
  step("the pen draws a wave {number} long with a tremor of {number}", (long, tremor) =>
    draws(
      Array.fromInitializer(~length=Float.toInt(long) + 1, index => {
        let x = Int.toFloat(index)
        ({x, y: 50. +. 20. *. Math.sin(x /. 30.) +. tremor *. Math.sin(x *. 2.3), p: 1.}: Ink.point)
      }),
    )
  )
  step("the pen draws a V from ({number},{number}) down to ({number},{number}) and up to ({number},{number})", (
    x0,
    y0,
    x1,
    y1,
    x2,
    y2,
  ) => {
    let along = (ax, ay, bx, by) =>
      Array.fromInitializer(~length=112, index => {
        let t = Int.toFloat(index) /. 111.
        ({x: ax +. (bx -. ax) *. t, y: ay +. (by -. ay) *. t, p: 1.}: Ink.point)
      })
    draws([...along(x0, y0, x1, y1), ...along(x1, y1, x2, y2)->Array.slice(~start=1)])
  })
  step("the pen draws a circle of radius {number}", radius =>
    draws(
      Array.fromInitializer(~length=315, index => {
        let a = Int.toFloat(index) /. 50.
        ({x: 60. +. radius *. Math.cos(a), y: 60. +. radius *. Math.sin(a), p: 1.}: Ink.point)
      }),
    )
  )
  step("the pen taps at ({number},{number})", (x, y) => draws([{x, y, p: 1.}]))

  step("the pad has {number} stroke(s)", (count: int) =>
    expect(pad.contents.strokes->Array.length).toBe(count)
  )
  step("the stroke keeps the raw points {string}", text =>
    expect(stroke().raw->Fixture.written).toBe(Fixture.points(text)->Fixture.written)
  )
  step("each new point leaves the line drawn before it as it was", () => {
    let raw = pad.contents.live->Option.mapOr([], live => live.raw)
    for count in 2 to raw->Array.length - 1 {
      let before = raw->Array.slice(~start=0, ~end=count)->Ink.live
      let after = raw->Array.slice(~start=0, ~end=count + 1)->Ink.live
      // All but the last piece, which ends at the pen.
      let drawn = before->String.slice(~start=0, ~end=before->String.lastIndexOf("L"))
      expect(after->String.startsWith(drawn)).toBe(true)
    }
  })
  step("the live line ends at ({number},{number})", (x, y) =>
    expect(
      pad.contents.live->Option.mapOr("", live => live.raw->Ink.live)->String.endsWith(`L${Ink.at({x, y, p: 1.})}`),
    ).toBe(true)
  )
  let rise = () =>
    dense()
    ->Array.filter(point => Math.abs(point.x -. bump.contents) < bump.contents /. 5.)
    ->Array.reduce(0., (most, point) => Math.max(most, Math.abs(point.y)))
  step("the fitted line rises at least {number} at the bump", least =>
    expect(rise()).toBeGreaterThanOrEqual(least)
  )
  step("the fitted line rises less than {number} at the bump", most => expect(rise()).toBeLessThan(most))
  step("every raw point is within {number} times the tolerance of the fitted line", times => {
    let limit = times *. Ink.tolerance(stroke().raw, pad.contents.settings)
    let line = dense()
    let farthest =
      stroke().raw->Array.reduce(0., (most, point) =>
        Math.max(most, line->Array.reduce(Float.Constants.positiveInfinity, (near, one) => Math.min(near, Ink.distance(one, point))))
      )
    expect(farthest).toBeLessThanOrEqual(limit)
  })
  step("the fitted line has a corner within {number} of ({number},{number})", (within, x, y) =>
    expect(
      fitted()->Ink.cornerPoints->Array.some(corner => Ink.distance(corner, {x, y, p: 1.}) <= within),
    ).toBe(true)
  )
  step("the fitted line has no corner", () => expect(fitted()->Ink.cornerPoints).toEqual([]))
  step("the fitted line is a dot at ({number},{number})", (x, y) =>
    expect(
      switch fitted() {
      | Dot(one) => Some((one.x, one.y))
      | Curves(_) => None
      },
    ).toEqual(Some((x, y)))
  )
  // The pressure that the stroke felt at its raw point (x,y).
  let felt = (x, y) => {
    let raw = stroke().raw
    let index = raw->Array.findIndex(point => point.x == x && point.y == y)
    Ink.felt(raw)->Array.getUnsafe(index)
  }
  step(
    "the stroke is {number} wide at ({number},{number}) and {number} wide at ({number},{number})",
    (w0, x0, y0, w1, x1, y1) => {
      let wide = (x, y) => Ink.width(pad.contents.settings, felt(x, y))
      expect(wide(x0, y0)).toBeCloseTo(w0, ~digits=2)
      expect(wide(x1, y1)).toBeCloseTo(w1, ~digits=2)
    },
  )
  let read = ref(None)
  step("the strokes are written to a file and read", async () => {
    let bytes = await File.encode(pad.contents.strokes, pad.contents.settings, ~withPressure=true)
    read := File.decode(bytes)->Array.at(-1)
  })
  let file = ref(None)
  let written = () => file.contents->Option.getOrThrow(~message="no file was written")
  let band = number =>
    File.table(written()).bands
    ->Array.find(one => one.number == number)
    ->Option.getOrThrow(~message=`the file has no band ${number->Int.toString}`)
  step("the strokes are written to a file", async () => {
    file := Some(await File.encode(pad.contents.strokes, pad.contents.settings))
  })
  step("a file with no band boxes and a stroke through {string}", async text => {
    Fixture.draws(pad.contents, Fixture.points(text))
    file := Some(await File.encode(pad.contents.strokes, pad.contents.settings, ~withBoxes=false))
  })
  step("the file is read", () => {
    pad := Fixture.pad(host)
    pad.contents.loads(File.decode(written()))
  })
  step("the file's band {number} has the box from ({number},{number}) to ({number},{number})", (
    number,
    left,
    top,
    right,
    bottom,
  ) => expect(band(number).box).toEqual(Some({left, top, right, bottom})))
  step("the file's band {number} has no box", number => expect(band(number).box).toEqual(None))
  step(
    "the stroke paints {number} wide at ({number},{number}) and {number} wide at ({number},{number})",
    (w0, x0, y0, w1, x1, y1) => {
      let painted = switch read.contents {
      | Some(one) => one
      | None => stroke()
      }
      let look: Ribbon.look = {
        half: Pad.widthOf(painted, pad.contents.settings) /. 2.,
        depth: 1.,
        color: {r: 0, g: 0, b: 0, a: 255},
      }
      let wide = (x, y) => {
        let index = painted.raw->Array.findIndex(point => point.x == x && point.y == y)
        if index < 0 {
          JsError.throwWithMessage(`the stroke has no point at (${x->Float.toString},${y->Float.toString})`)
        }
        let along =
          painted.raw
          ->Array.slice(~start=0, ~end=index + 1)
          ->Array.reduceWithIndex(0., (sum, point, at) =>
            switch painted.raw[at - 1] {
            | Some(before) if at > 0 => sum +. Ink.distance(before, point)
            | _ => sum
            }
          )
        2. *. Ribbons.halfOf(painted, look, ~normal=pad.contents.settings.normal)->Option.mapOr(look.half, halfAt => halfAt(along))
      }
      expect(wide(x0, y0)).toBeCloseTo(w0, ~digits=2)
      expect(wide(x1, y1)).toBeCloseTo(w1, ~digits=2)
    },
  )
  step("the pressure is {number} at ({number},{number})", (pressure, x, y) =>
    expect(felt(x, y)).toBeCloseTo(pressure, ~digits=3)
  )
  step(
    "the pen draws through ({number},{number}) at pressure {number} at {number} ms and ({number},{number}) at pressure {number} at {number} ms",
    (x0, y0, p0, t0, x1, y1, p1, t1) => draws([{x: x0, y: y0, p: p0, t: t0}, {x: x1, y: y1, p: p1, t: t1}]),
  )
  step("the pen draws through {string} at pressure {string}, {number} ms apart", (text, pressures, ms) => {
    let pressures = pressures->String.split(" ")->Array.map(one => one->Float.fromString->Option.getOrThrow)
    draws(
      Fixture.points(text)->Array.mapWithIndex((point, index) => {
        ...point,
        p: pressures->Array.getUnsafe(index),
        t: Int.toFloat(index) *. ms,
      }),
    )
  })

  step("the pad reloads", () => pad := Fixture.pad(host))
  step("the setting {string} reads {number}", (name, value: float) =>
    expect(
      switch name {
      | "smoothing" => pad.contents.settings.smoothing
      | "corners" => pad.contents.settings.corners
      | "width" => pad.contents.settings.width
      | _ => JsError.throwWithMessage(`no setting ${name}`)
      },
    ).toBe(value)
  )
})
