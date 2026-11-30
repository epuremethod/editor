open EpureVitest

// Steps for Painting.feature. The view is at the top left corner with zoom
// 1, so screen points and pad points are the same, and it is 1024 by 768.
// After each act, the finished ink and the live stroke follow the pad, as
// the painter does.

given("a blank pad", ({step}) => {
  let pad = Fixture.pad(Fixture.host())
  let ribbons = Ribbons.make()
  let live = Ribbons.live()
  let looks: Ribbons.looks = (stroke, ~depth) =>
    Look.make(stroke, ~theme=pad.theme, ~tokens=pad.tokens, ~settings=pad.settings, ~depth)
  let follows = () => {
    pad.live->Option.forEach(live => ribbons.fresh->Set.add(live.id))
    ignore(Ribbons.syncs(ribbons, pad.strokes, ~settings=pad.settings, ~looks))
    Ribbons.lives(live, pad.live, ~tail=pad.tail, ~looks, ~normal=pad.settings.normal, ~seed=pad.strokes->Array.length)
  }
  let named = Dict.make()
  let draws = text => {
    Fixture.draws(pad, Fixture.points(text))
    follows()
  }
  let drawsNamed = (name, text) => {
    draws(text)
    pad.strokes->Array.at(-1)->Option.forEach(last => named->Dict.set(name, last.id))
  }
  let idOf = name => named->Dict.get(name)->Option.getOrThrow(~message=`no stroke ${name}`)
  let nameOf = id =>
    named->Dict.toArray->Array.find(((_, one)) => one == id)->Option.mapOr(id, ((name, _)) => name)
  let point = (x, y): Gesture.spot => {x, y}
  let view = (): Ink.bounds => {
    let {x, y, zoom} = pad.view
    {left: x, top: y, right: x +. 1024. /. zoom, bottom: y +. 768. /. zoom}
  }
  let firstColor = () => {
    let color = Ribbons.colorOf(ribbons, 0)
    (color.r, color.g, color.b, color.a)
  }
  let curves = () => {
    let last = pad.strokes->Array.at(-1)->Option.getOrThrow(~message="the pad has no stroke")
    Ribbons.curvesOf(ribbons, last.id)
  }

  step("I set the width to {number}", width => pad.sets({...pad.settings, width}))
  step("the theme is dark", () => pad.theme = "dark")
  step("the host lays a backdrop", () => pad.lays(Some({paper: "white", tiles: [], kept: []})))
  step("the host turns the glaze on", () => pad.glaze = true)
  step("the ink is laid once and multiplies the page", () => expect(Pad.glazes(pad)).toEqual(Some(Effect.Multiply)))
  step("the ink is laid once and screens the page", () => expect(Pad.glazes(pad)).toEqual(Some(Effect.Screen)))
  step("the ink is drawn straight on the canvas", () => expect(Pad.glazes(pad)).toEqual(None))
  step("the host loads a watercolor stroke through {string}", text => {
    pad.loads([{id: "1", order: 16, raw: Fixture.points(text), brush: Brush.watercolor}])
    follows()
  })

  step("the pen taps ({number},{number})", (x, y) => {
    Fixture.draws(pad, [{x, y, p: 1.}])
    follows()
  })
  step("the pen draws through {string}", draws)
  step("the pen drew a stroke {string} through {string}", drawsNamed)
  step("the pen draws a stroke {string} through {string}", drawsNamed)
  step("the pen draws a circle of radius {number} around ({number},{number})", (r, cx, cy) => {
    Fixture.draws(
      pad,
      Array.fromInitializer(~length=361, index => {
        let angle = Int.toFloat(index) *. Math.Constants.pi /. 180.
        ({x: cx +. r *. Math.cos(angle), y: cy +. r *. Math.sin(angle), p: 1.}: Ink.point)
      }),
    )
    follows()
  })
  step("the pen draws a half circle of radius {number} from ({number},{number}) over ({number},{number}) to ({number},{number})", (
    r,
    x0,
    y0,
    xm,
    ym,
    x1,
    y1,
  ) => {
    let cx = (x0 +. x1) /. 2.
    let cy = (y0 +. y1) /. 2.
    let start = Math.atan2(~y=y0 -. cy, ~x=x0 -. cx)
    let middle = turn => (cx +. r *. Math.cos(start +. turn /. 2.), cy +. r *. Math.sin(start +. turn /. 2.))
    let (mx, my) = middle(Math.Constants.pi)
    let turn = Math.hypot(mx -. xm, my -. ym) < 1. ? Math.Constants.pi : -.Math.Constants.pi
    Fixture.draws(
      pad,
      Array.fromInitializer(~length=181, index => {
        let angle = start +. turn *. Int.toFloat(index) /. 180.
        ({x: cx +. r *. Math.cos(angle), y: cy +. r *. Math.sin(angle), p: 1.}: Ink.point)
      }),
    )
    follows()
  })
  step("I zoom to {number}", zoom => {
    pad.view = {...pad.view, zoom}
    follows()
  })
  step("I pan the view to ({number},{number})", (x, y) => {
    pad.view = {...pad.view, x, y}
    follows()
  })
  let checks = []
  step("the pen writes through {string} without lifting", text => {
    let points = Fixture.points(text)
    let at = (p: Ink.point) => Fixture.pointer(~id=Fixture.pen, ~kind=Pen, ~x=p.x, ~y=p.y)
    pad.takes(Down(at(points->Array.getUnsafe(0))))
    follows()
    points->Array.forEachWithIndex((p, index) =>
      if index > 0 {
        let frozen = live.frozen
        let before = Ribbons.liveCurves(live)->Array.slice(~start=0, ~end=frozen)
        pad.takes(Move(at(p)))
        follows()
        checks->Array.push(
          live.written >= frozen && Ribbons.liveCurves(live)->Array.slice(~start=0, ~end=frozen) == before,
        )
      }
    )
  })
  step("the live ribbon froze at least {number} curve", (count: int) => expect(live.frozen >= count).toBe(true))
  step("each new point leaves the curves the live ribbon sent before the tail as they were", () => {
    expect(checks->Array.length > 0).toBe(true)
    expect(checks->Array.every(kept => kept)).toBe(true)
  })
  let goes = (x0, y0, p0, x1, y1, p1) => {
    let at = (x, y, pressure) => Fixture.pointer(~id=Fixture.pen, ~kind=Pen, ~x, ~y, ~pressure)
    pad.takes(Down(at(x0, y0, p0)))
    for index in 1 to 20 {
      let t = Int.toFloat(index) /. 20.
      pad.takes(Move(at(x0 +. (x1 -. x0) *. t, y0 +. (y1 -. y0) *. t, p0 +. (p1 -. p0) *. t)))
    }
    follows()
  }
  step("the pen goes down at ({number},{number}) and moves to ({number},{number})", (x0, y0, x1, y1) =>
    goes(x0, y0, 1., x1, y1, 1.)
  )
  step(
    "the pen goes down at ({number},{number}) at pressure {number} and moves to ({number},{number}) at pressure {number}",
    goes,
  )
  step("I turn the pressure on", () => pad.sets({...pad.settings, pressure: true}))
  step("I set the normal pressure to {number}", normal => {
    pad.sets({...pad.settings, normal})
    follows()
  })
  step("the pen draws through ({number},{number}) at pressure {number} and ({number},{number}) at pressure {number}", (
    x0,
    y0,
    p0,
    x1,
    y1,
    p1,
  ) => {
    Fixture.draws(pad, [{x: x0, y: y0, p: p0}, {x: x1, y: y1, p: p1}])
    follows()
  })
  let paints = text => {
    pad.sets({...pad.settings, tool: "paint"})
    draws(text)
    pad.sets({...pad.settings, tool: "ink"})
  }
  step("the paint tool draws through {string}", paints)
  step("the paint tool drew through {string}", paints)
  step("the eraser goes from ({number},{number}) to ({number},{number})", (x0, y0, x1, y1) => {
    pad.sets({...pad.settings, tool: "eraser"})
    Fixture.draws(
      pad,
      Array.fromInitializer(~length=101, index => {
        let t = Int.toFloat(index) /. 100.
        ({x: x0 +. (x1 -. x0) *. t, y: y0 +. (y1 -. y0) *. t, p: 1.}: Ink.point)
      }),
    )
    pad.sets({...pad.settings, tool: "ink"})
    follows()
  })
  step("one finger circled through {string}", text => {
    Fixture.traces(pad, Fixture.points(text))
    follows()
  })
  step("I delete the selection", () => {
    pad.deletes()
    follows()
  })
  step("one finger drags from ({number},{number}) to ({number},{number}) and stays down", (x0, y0, x1, y1) => {
    let id = Fixture.finger()
    let at = (x, y) => Fixture.pointer(~id, ~kind=Touch, ~x, ~y)
    pad.takes(Down(at(x0, y0)))
    [0.25, 0.5, 0.75, 1.]->Array.forEach(t => pad.takes(Move(at(x0 +. (x1 -. x0) *. t, y0 +. (y1 -. y0) *. t))))
    follows()
  })

  step("the pen writes through {string} from {number} s to {number} s", (text, from, until) => {
    let points = Fixture.points(text)
    let a = points->Array.getUnsafe(0)
    let b = points->Array.at(-1)->Option.getOrThrow
    let at = k => {
      let k = Int.toFloat(k) /. 20.
      Fixture.pointer(
        ~id=Fixture.pen,
        ~kind=Pen,
        ~x=a.x +. (b.x -. a.x) *. k,
        ~y=a.y +. (b.y -. a.y) *. k,
        ~t=(from +. (until -. from) *. k) *. 1000.,
      )
    }
    pad.takes(Down(at(0)))
    follows()
    for k in 1 to 20 {
      pad.takes(Move(at(k)))
    }
    pad.takes(Up(at(20)))
    follows()
  })
  step("the pad loads a stroke through {string} written at {number} s", (text, time) => {
    let raw = Fixture.points(text)->Array.map(point => {...point, t: time *. 1000.})
    pad.loads([{id: "loaded", raw, line: Straight(raw)}])
    follows()
  })
  let ink = (x, y) =>
    Ribbons.inkAt(ribbons, point(x, y))->Option.getOrThrow(~message=`no ink at (${x->Float.toString},${y->Float.toString})`)
  step("the ink at ({number},{number}) lies {number} along its stroke", (x, y, along) =>
    expect(ink(x, y).along).toBeCloseTo(along, ~digits=3)
  )
  step("the ink at ({number},{number}) lies {number} along its stroke, within {number}", (x, y, along, most) =>
    expect(Math.abs(ink(x, y).along -. along) <= most).toBe(true)
  )
  step("the ink at ({number},{number}) was written at {number} s", (x, y, time) =>
    expect(ink(x, y).born).toBeCloseTo(time, ~digits=2)
  )
  step("the ink at ({number},{number}) was written long ago", (x, y) => expect(ink(x, y).born).toBe(Ribbons.never))
  step("the ink of the stroke {string} has the number {number}", (name, number) => {
    let first = Ribbons.curvesOf(ribbons, idOf(name))->Array.getUnsafe(0)
    expect(ink(first.p0.x, first.p0.y).number).toBe(number)
  })

  step("the ribbon covers ({number},{number})", (x, y) =>
    expect(Ribbons.covers(ribbons, point(x, y))).toBe(true)
  )
  step("the ribbon does not cover ({number},{number})", (x, y) =>
    expect(Ribbons.covers(ribbons, point(x, y))).toBe(false)
  )
  step("the live ribbon covers ({number},{number})", (x, y) =>
    expect(Ribbons.liveCovers(live, point(x, y))).toBe(true)
  )
  step("the live ribbon does not cover ({number},{number})", (x, y) =>
    expect(Ribbons.liveCovers(live, point(x, y))).toBe(false)
  )
  // The farthest the pieces of the curves lie from the curves, in pixels.
  let farthest = zoom =>
    curves()->Array.reduce(0., (most, curve) => {
      let n = Curve.pieces(curve, ~scale=zoom)
      let on = t => Ink.bezier(curve, t)
      Array.fromInitializer(~length=n, k => k)->Array.reduce(most, (most, k) => {
        let a = on(Int.toFloat(k) /. Int.toFloat(n))
        let b = on(Int.toFloat(k + 1) /. Int.toFloat(n))
        Array.fromInitializer(~length=17, j => j)->Array.reduce(most, (most, j) => {
          let p = on((Int.toFloat(k) +. Int.toFloat(j) /. 16.) /. Int.toFloat(n))
          let dx = b.x -. a.x
          let dy = b.y -. a.y
          let length = dx *. dx +. dy *. dy
          let t = length == 0. ? 0. : Math.max(0., Math.min(1., ((p.x -. a.x) *. dx +. (p.y -. a.y) *. dy) /. length))
          Math.max(most, Math.hypot(p.x -. a.x -. t *. dx, p.y -. a.y -. t *. dy) *. zoom)
        })
      })
    })
  let pieces = zoom => curves()->Array.reduce(0, (sum, curve) => sum + Curve.pieces(curve, ~scale=zoom))
  step("at zoom {number} every piece is within {number} px of the stroke's curves", (zoom, most) => {
    expect(curves()->Array.length > 0).toBe(true)
    expect(farthest(zoom) <= most).toBe(true)
  })
  step("the curves take more pieces at zoom {number} than at zoom {number}", (more, less) =>
    expect(pieces(more) > pieces(less)).toBe(true)
  )
  step("at zoom {number} each curve of the stroke takes {number} piece", (zoom, count: int) => {
    expect(curves()->Array.length > 0).toBe(true)
    curves()->Array.forEach(curve => expect(Curve.pieces(curve, ~scale=zoom)).toBe(count))
  })
  step("at zoom {number} each curve of the stroke takes {number} pieces at most", (zoom, most) => {
    expect(curves()->Array.length > 0).toBe(true)
    curves()->Array.forEach(curve => expect(Math.ceil(Curve.need(curve, ~scale=zoom)) <= most).toBe(true))
  })
  step("the stroke {string} is nearer than the stroke {string}", (near, far) => {
    let depth = name => Ribbons.depthOf(ribbons.places->Dict.get(idOf(name))->Option.getOrThrow)
    expect(depth(near) < depth(far)).toBe(true)
  })
  step("the buffer was not built again", () => expect(ribbons.builds).toBe(0))
  step("the buffer was built again with {number} stroke", count => {
    expect(ribbons.builds > 0).toBe(true)
    expect(Int.toFloat(ribbons.known->Array.length)).toBe(count)
  })
  let parts = () => Ribbons.parts(ribbons, ~view=view(), ~moving=pad.hand == Moving ? pad.selection : [])
  let names = ranges => ranges->Array.flatMap(range => Ribbons.idsIn(ribbons, range))->Array.map(nameOf)->Array.join(" ")
  step("the frame draws {string}", still => {
    let (stays, _) = parts()
    expect(names(stays)).toBe(still)
  })
  step("the frame draws the lines in {number} call", (count: int) => {
    let (stays, _) = parts()
    expect(stays->Array.length).toBe(count)
  })
  step("the frame draws no paint area", () => expect(Ribbons.areasIn(ribbons, ~view=view())).toEqual([]))
  step("the frame draws {string}, then {string} moved by ({number},{number})", (still, moved, dx, dy) => {
    let (stays, moves) = parts()
    expect(names(stays)).toBe(still)
    expect(names(moves)).toBe(moved)
    expect((pad.moved.x, pad.moved.y)).toEqual((dx, dy))
  })
  let numbers = text =>
    switch text->String.split(" ")->Array.map(word => Float.parseFloat(word)) {
    | [a, b, c, d] => (a, b, c, d)
    | _ => throw(Failure(`four numbers, not "${text}"`))
    }
  step("the host gives the numbers {string}", text => pad.host = numbers(text))
  step("the host's numbers are {string}", text => {
    let (a, b, c, d) = pad.host
    expect((a, b, c, d)).toEqual(numbers(text))
  })
  step("every shader of a ribbon, particles and screen pass declares {string}", line => {
    let passes: array<Effect.pass> = [
      Ribbon({}),
      Particles({count: 1, vertex: "Spark spark(int id) { return none(id); }"}),
      Screen({fragment: "vec4 fragment(vec2 at) { return below(at); }"}),
    ]
    passes->Array.forEach(pass => {
      let (vertex, fragment) = Effect.sources(pass)->Option.getOrThrow
      expect(vertex->String.includes(line)).toBe(true)
      expect(fragment->String.includes(line)).toBe(true)
    })
  })
  step("the ribbon has the dark theme's text color", () => {
    let (_, dark) = Ink.text
    let color = Ribbon.colorOf(Ink.opaque(dark), 1.)
    let (r, g, b, _) = firstColor()
    expect((r, g, b)).toEqual((color.r, color.g, color.b))
  })
  step("the ribbon's opacity is {number}", opacity => {
    let (_, _, _, a) = firstColor()
    expect(Math.abs(Int.toFloat(a) /. 255. -. opacity) < 0.01).toBe(true)
  })

  let shots: array<Pad.shot> = []
  let picture = ref(None)
  let shot = () => shots->Array.at(-1)->Option.getOrThrow(~message="the painter drew no snapshot")
  step("a painter that keeps its snapshots", () =>
    pad.shoots = Some(shot => {
      shots->Array.push(shot)
      Some("picture")
    })
  )
  step("the host asks a snapshot of {number} by {number} at ({number},{number}) with scale {number}", (
    width,
    height,
    x,
    y,
    scale,
  ) =>
    picture := Pad.shoot(pad, ~x, ~y, ~width, ~height, ~scale)
  )
  step("the painter draws from ({number},{number}) with {number} pixels for each unit", (x, y, k) =>
    expect((shot().x, shot().y, shot().k)).toEqual((x, y, k))
  )
  step("the painter draws {number} by {number} pixels", (w, h) =>
    expect((Int.toFloat(shot().w), Int.toFloat(shot().h))).toEqual((w, h))
  )
  step("the host gets no picture", () => expect(picture.contents).toEqual(None))
})
