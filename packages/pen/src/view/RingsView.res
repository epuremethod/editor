open TiliaReact

// The rings as SVG, over the ink, in screen pixels. The surface keeps the
// finger, so nothing here takes a pointer.

let number = Ink.number

let hexPoints = (c: Rings.spot, r, ~angle=0.) =>
  Array.fromInitializer(~length=6, index => {
    let a = angle +. Int.toFloat(index) *. Rings.pi /. 3.
    `${number(c.x +. Math.cos(a) *. r)},${number(c.y +. Math.sin(a) *. r)}`
  })->Array.join(" ")

let hexagon = (key, c, r, fill, ~ring=?, ~angle=0., ~opacity=1.) =>
  <polygon
    key
    points={hexPoints(c, r, ~angle)}
    fill
    fillOpacity={Float.toString(opacity)}
    stroke=?ring
    strokeWidth={ring == None ? "0" : "2"}
  />

let wedgePath = (lane: int, c: Rings.spot) => {
  let a = Rings.laneAngle(lane)
  let half = Rings.pi /. Int.toFloat(Rings.lanes) +. 0.01
  let at = (r, t) => `${number(c.x +. Math.cos(t) *. r)} ${number(c.y +. Math.sin(t) *. r)}`
  let outer = Rings.wedgeOuter
  let inner = Rings.wedgeInner
  `M${at(outer, a -. half)}A${number(outer)} ${number(outer)} 0 0 1 ${at(outer, a +. half)}L${at(inner, a +. half)}A${number(inner)} ${number(inner)} 0 0 0 ${at(inner, a -. half)}Z`
}

let wedge = (key, lane, c, fill, ~ring=?, ~opacity=1.) =>
  <path
    key
    d={wedgePath(lane, c)}
    fill
    stroke=?ring
    strokeWidth={ring == None ? "0" : "2"}
    fillOpacity={Float.toString(opacity)}
  />

let circle = (cx, cy, r, attrs: JsxDOM.domProps) =>
  React.cloneElement(
    <circle cx={number(cx)} cy={number(cy)} r={number(r)} />,
    attrs,
  )

/** An icon, around (0,0) in a 16 unit square. A name of Symbols is a path;
 * the others are the tools and switches of the rings. */
let icon = (name: string, ~ink: string, ~width as lineWidth=3., ()) => {
  let solid = (children) => <g fill=ink stroke="none"> children </g>
  let line = (~w=1.5, children) =>
    <g fill="none" stroke=ink strokeWidth={Float.toString(w)} strokeLinecap="round"> children </g>
  switch Symbols.all->Dict.get(name) {
  | Some({d, line: isLine}) =>
    isLine
      ? <path d fill="none" stroke=ink strokeWidth="1.6" strokeLinecap="round" />
      : <path d fill=ink fillRule="evenodd" />
  | None =>
    switch name {
    | "color" => line(~w=3., <circle cx="0" cy="0" r="6" />)
    | "rings" => line(~w=4., <path d="M-9.8 3A11 11 0 0 1 9.8 3" strokeLinecap="butt" />)
    | "turns" => solid(<path d="M0 8L-9.6 -3.5A15 15 0 0 1 9.6 -3.5Z" />)
    | "compass" =>
      line(
        Array.fromInitializer(~length=6, index => {
          let d = Rings.compassDir(index)
          <line
            key={index->Int.toString}
            x1={number(d.x *. 3.)}
            y1={number(d.y *. 3.)}
            x2={number(d.x *. 8.)}
            y2={number(d.y *. 8.)}
          />
        })->React.array,
      )
    | "light" | "dark" =>
      <>
        {line(<circle cx="0" cy="0" r="7" />)}
        {solid(<path d="M0 -7A7 7 0 0 1 0 7Z" />)}
      </>
    | "gaps" => line(~w=3., <path d="M4.85 -3.53A6 6 0 1 1 -4.85 -3.53" />)
    | "smooth" => solid(<circle cx="0" cy="0" r="6.5" />)
    | "hexagons" => line(<polygon points={hexPoints({x: 0., y: 0.}, 7.5)} />)
    | "right" | "left" =>
      <text textAnchor="middle" dominantBaseline="middle" fontSize="13px" fontFamily="ui-monospace, monospace" fill=ink y="1">
        {React.string(name == "right" ? "R" : "L")}
      </text>
    | "more" =>
      solid(
        Array.fromInitializer(~length=8, index => {
          let a = Int.toFloat(index) *. Rings.pi /. 4.
          <circle
            key={index->Int.toString}
            cx={number(Math.cos(a) *. 7.)}
            cy={number(Math.sin(a) *. 7.)}
            r="1.9"
          />
        })->React.array,
      )
    | "width" => line(~w=Math.min(lineWidth, 10.), <line x1="-7" y1="0" x2="7" y2="0" />)
    | "pen" =>
      <g transform="rotate(-45)">
        {solid(
          <>
            <rect x="-8" y="-2.5" width="11" height="5" />
            <polygon points="4,-2.5 9,0 4,2.5" />
          </>,
        )}
      </g>
    | "paint" =>
      <g transform="rotate(-45)">
        {solid(
          <>
            <rect x="-9" y="-1.25" width="9" height="2.5" />
            <circle cx="4" cy="0" r="5" />
          </>,
        )}
      </g>
    | "eraser" =>
      <g transform="rotate(-45)">
        {solid(<rect x="-7" y="-4" width="7" height="8" />)}
        {line(<rect x="-7" y="-4" width="14" height="8" />)}
      </g>
    | _ =>
      <g transform={name == "redo" ? "scale(-1 1)" : ""}>
        {line(<path d="M-5.71 -.85A6 6 0 1 1 2.72 6.35" />)}
        {solid(<polygon points="-9.5,-3.5 -2.5,-4 -6,2.5" />)}
      </g>
    }
  }
}

type look = {name: string, fill?: string, ink?: string, active?: bool, idle?: bool}

let inkOn = (color: Color.t) => color.l > 0.62 ? "#000" : "#fff"

let chosen = (name, ~fill="#000", ~ink="#fff"): look => {name, fill, ink}

let lookOf = (item: Rings.item, pad: Pad.t): look => {
  let settings = pad.settings
  let cell = (color: Color.t, name): look => {
    {name, fill: Color.css(color), ink: inkOn(color)}
  }
  switch item {
  | PaletteCell => {
      let (_, palette) = Pad.paletteOf(settings)
      {name: palette.symbol}
    }
  | Family(f) => {
      let family = Palette.families->Array.getUnsafe(f)
      cell(family.color, family.symbol)
    }
  | Choice(f, p, place) => {
      let palette = (Palette.families->Array.getUnsafe(f)).palettes->Array.getUnsafe(p)
      cell(Pad.colorsOf(palette, pad)->Array.getUnsafe(place), "")
    }
  | Palette(f, p) => {
      let palette = (Palette.families->Array.getUnsafe(f)).palettes->Array.getUnsafe(p)
      cell(palette.colors->Array.getUnsafe(0), palette.symbol)
    }
  | Switch(Hand) => {name: settings.hand}
  | Switch(Form) => {name: settings.form}
  | Switch(ThemeSwitch) =>
    pad.theme == "dark"
      ? {...chosen("dark"), idle: !pad.themeSwitch}
      : {name: "light", idle: !pad.themeSwitch}
  | Switch(Gaps) => settings.gaps ? chosen("gaps") : {name: "gaps"}
  | Input(name) => settings.design == name ? chosen(name) : {name: name}
  | Tool(tool) => {
      let name = switch tool {
      | Undo => "undo"
      | Redo => "redo"
      | Paint => "paint"
      | Pen => "pen"
      | Eraser => "eraser"
      }
      let active = name == (pad.settings.tool == "ink" ? "pen" : pad.settings.tool)
      let idle = (name == "undo" && !pad.undoable) || (name == "redo" && !pad.redoable)
      {name, active, idle}
    }
  | ColorInput => {name: "color"}
  | More => {name: "more"}
  | Width => {name: "width"}
  | _ => {name: ""}
  }
}

// The selectors, kept from drawing again while the finger only moves.

module RingSlices = {
  @react.component
  let make = (~ring: Rings.ring, ~form: string, ~gaps: bool, ~peek: option<float>, ~memoKey as _: string) => {
    let base = Math.atan2(~y=ring.dir.y, ~x=ring.dir.x)
    let reach = peek->Option.getOr(ring.reach)
    let per = 2. *. Rings.pi /. Rings.turns
    let mid = Rings.apexBack +. Rings.depth /. 2.
    let paint = (f, steps) => {
      let c = Rings.around(ring.base, ring.param, f, steps)
      gaps && ring.param != Rings.C && !Color.inRange(c) ? "#2b2b2b" : Color.css(c)
    }
    let label = {
      let a = base -. reach -. 0.12
      <text
        x={number(ring.apex.x +. Math.cos(a) *. mid)}
        y={number(ring.apex.y +. Math.sin(a) *. mid +. 4.)}
        textAnchor="middle"
        fontSize="12px"
        fontFamily="ui-monospace, monospace"
        fill="#6b6b6b"
      >
        {React.string(Rings.paramName(ring.param))}
      </text>
    }
    if form == "hexagons" {
      let step = per /. Int.toFloat(Rings.ringSteps)
      let size = Math.min(Rings.depth /. 2. -. 4., mid *. step /. 2. -. 1.)
      let far = Math.floor(reach /. step +. 1e-9)->Float.toInt
      let near = Math.abs(Int.toFloat(far) *. step -. Rings.pi) < 1e-6 ? far - 1 : far
      <g>
        {Array.fromInitializer(~length=far + near + 1, index => {
          let k = index - near
          let a = base +. Int.toFloat(k) *. step
          hexagon(
            k->Int.toString,
            ({x: ring.apex.x +. Math.cos(a) *. mid, y: ring.apex.y +. Math.sin(a) *. mid}: Rings.spot),
            size,
            paint(Int.toFloat(k) /. Int.toFloat(Rings.ringSteps), Rings.ringSteps),
            ~angle=a,
          )
        })->React.array}
        label
      </g>
    } else {
      let slices = Math.ceil(48. *. reach)->Float.toInt
      <g>
        {Array.fromInitializer(~length=slices, index => {
          let a0 = -.reach +. 2. *. reach *. Int.toFloat(index) /. Int.toFloat(slices)
          let a1 = -.reach +. 2. *. reach *. Int.toFloat(index + 1) /. Int.toFloat(slices)
          let at = (r, t) => `${number(ring.apex.x +. Math.cos(t) *. r)} ${number(ring.apex.y +. Math.sin(t) *. r)}`
          let outer = Rings.apexBack +. Rings.depth
          let inner = Rings.apexBack
          <path
            key={index->Int.toString}
            d={`M${at(outer, base +. a0)}A${number(outer)} ${number(outer)} 0 0 1 ${at(outer, base +. a1 +. 0.01)}L${at(inner, base +. a1 +. 0.01)}A${number(inner)} ${number(inner)} 0 0 0 ${at(inner, base +. a0)}Z`}
            fill={paint((a0 +. a1) /. 2. /. per, 0)}
          />
        })->React.array}
        label
      </g>
    }
  }
  let make = React.memoCustomCompareProps(make, (a, b) => a.memoKey == b.memoKey)
}

module FanSlices = {
  @react.component
  let make = (~fan: Rings.fan, ~form: string, ~gaps: bool, ~memoKey as _: string) => {
    let reach = Math.max(Rings.safe +. Rings.fullOf(fan.param), fan.fanReach)
    let angle = Math.atan2(~y=fan.axis.y, ~x=fan.axis.x)
    let n = fan.node
    let apex = Rings.sub(n, Rings.scale(fan.axis, Rings.fanBack))
    let spread = 0.65
    let paint = (f, steps) => {
      let c = Rings.around(fan.base, fan.param, f, steps)
      gaps && fan.param != Rings.C && !Color.inRange(c) ? "#2b2b2b" : Color.css(c)
    }
    let end = Rings.add(n, Rings.scale(fan.axis, reach +. 16.))
    let label =
      <text
        x={number(end.x)}
        y={number(end.y +. 4.)}
        textAnchor="middle"
        fontSize="12px"
        fontFamily="ui-monospace, monospace"
        fill="#6b6b6b"
      >
        {React.string(`${Rings.paramName(fan.param)} ${fan.sign > 0. ? "+" : "−"}`)}
      </text>
    if form == "hexagons" {
      let side = Rings.right(fan.axis)
      let rows = Math.ceil((Rings.fanBack +. reach) /. Rings.hexCorner)->Float.toInt
      let cells = []
      for q in -2 to rows {
        for k in -rows to rows {
          let x = Rings.hexCorner *. 1.5 *. Int.toFloat(q)
          let y = Rings.hexCorner *. Math.sqrt(3.) *. (Int.toFloat(k) +. Int.toFloat(q) /. 2.)
          let r = Math.hypot(x +. Rings.fanBack, y)
          if r >= Rings.fanBack -. Rings.hexCorner /. 2. && r <= Rings.fanBack +. reach && Math.abs(Math.atan2(~y, ~x=x +. Rings.fanBack)) <= spread {
            let c = Rings.add(n, Rings.add(Rings.scale(fan.axis, x), Rings.scale(side, y)))
            cells->Array.push(
              hexagon(
                `${q->Int.toString}-${k->Int.toString}`,
                c,
                Rings.hexCorner -. 1.,
                paint(Rings.inFan(fan, c, ~form), Rings.steps),
                ~angle,
              ),
            )
          }
        }
      }
      <g> {cells->React.array} label </g>
    } else {
      let band = 4.
      let bands = []
      let r = ref(Rings.fanBack)
      let index = ref(0)
      while r.contents < Rings.fanBack +. reach {
        let inner = r.contents
        let outer = inner +. band +. 0.6
        let at = (radius, t) => `${number(apex.x +. Math.cos(t) *. radius)} ${number(apex.y +. Math.sin(t) *. radius)}`
        bands->Array.push(
          <path
            key={index.contents->Int.toString}
            d={`M${at(outer, angle -. spread)}A${number(outer)} ${number(outer)} 0 0 1 ${at(outer, angle +. spread)}L${at(inner, angle +. spread)}A${number(inner)} ${number(inner)} 0 0 0 ${at(inner, angle -. spread)}Z`}
            fill={paint(Rings.inFan(fan, Rings.add(apex, Rings.scale(fan.axis, inner +. band /. 2.)), ~form), 0)}
          />,
        )
        r := inner +. band
        index := index.contents + 1
      }
      <g> {bands->React.array} label </g>
    }
  }
  let make = React.memoCustomCompareProps(make, (a, b) => a.memoKey == b.memoKey)
}

module Selectors = {
  let keyOfRing = (ring: Rings.ring, ~form, ~gaps, ~peek) =>
    [
      ring.apex.x, ring.apex.y, ring.dir.x, ring.dir.y, ring.base.l, ring.base.c, ring.base.h, ring.reach,
    ]->Array.map(value => Float.toString(value))->Array.join(",") ++ `|${Rings.paramName(ring.param)}|${form}|${gaps ? "g" : ""}|${peek->Option.mapOr("", value => Float.toString(value))}`

  let keyOfFan = (fan: Rings.fan, ~form, ~gaps) =>
    [fan.node.x, fan.node.y, fan.axis.x, fan.axis.y, fan.base.l, fan.base.c, fan.base.h, fan.fanReach, fan.sign]->Array.map(value => Float.toString(value))->Array.join(",") ++ `|${Rings.paramName(fan.param)}|${form}|${gaps ? "g" : ""}`

  @react.component
  let make = (~menu: Rings.t, ~settings: Ink.settings, ~entered: bool) => {
    let form = settings.form
    let gaps = settings.gaps
    switch menu.stack {
    | NoStack => React.null
    | CompassStack(stack) =>
      entered
        ? {
            let top = stack->Array.getUnsafe(stack->Array.length - 1)
            let at = i => Rings.add(top.at, Rings.scale(Rings.compassDir(i), Rings.hop))
            let cell = Rings.compassCell(top.at, menu.finger)
            <g>
              {hexagon("center", top.at, Rings.cell +. 0.4, Color.css(top.color))}
              {Array.fromInitializer(~length=6, i =>
                hexagon(i->Int.toString, at(i), Rings.cell +. 0.4, Color.css(Rings.compassNext(top, i)))
              )->React.array}
              {hexagon(
                "outline",
                cell->Option.mapOr(top.at, at),
                Rings.cell -. 1.,
                "transparent",
                ~ring="#000",
              )}
            </g>
          }
        : React.null
    | RingStack(stack) => {
        let last = stack->Array.length - 1
        <g>
          <g opacity="0.3">
            {stack
            ->Array.slice(~start=0, ~end=last)
            ->Array.mapWithIndex((ring, index) => {
              let key = keyOfRing(ring, ~form, ~gaps, ~peek=None)
              <RingSlices key={`${index->Int.toString}`} ring form gaps peek=None memoKey=key />
            })
            ->React.array}
          </g>
          {
            let ring = stack->Array.getUnsafe(last)
            <RingSlices key="last" ring form gaps peek=None memoKey={keyOfRing(ring, ~form, ~gaps, ~peek=None)} />
          }
          {if entered {
            let ring = stack->Array.getUnsafe(last)
            let next = Rings.afterRing(ring, Rings.inRing(ring, menu.finger), ~form, ~gaps)
            <RingSlices key="next" ring=next form gaps peek=Some(Rings.peek) memoKey={keyOfRing(next, ~form, ~gaps, ~peek=Some(Rings.peek))} />
          } else {
            React.null
          }}
        </g>
      }
    | FanStack(stack) => {
        let last = stack->Array.length - 1
        <g>
          <g opacity="0.3">
            {stack
            ->Array.slice(~start=0, ~end=last)
            ->Array.mapWithIndex((fan, index) => {
              <FanSlices key={index->Int.toString} fan form gaps memoKey={keyOfFan(fan, ~form, ~gaps)} />
            })
            ->React.array}
          </g>
          {
            let fan = stack->Array.getUnsafe(last)
            <FanSlices key="last" fan form gaps memoKey={keyOfFan(fan, ~form, ~gaps)} />
          }
        </g>
      }
    }
  }
}

/** The width's preview, in the top corner away from the hand, and the
 * color's preview, far from the center on the side away from the hand. */
let gauge = (value: float, ~opacity: float, ~hand: string, ~width: float) => {
  let margin = 14.
  let w = Math.max(132., value +. 60.)
  let h = Math.max(62., value +. 44.)
  let x = hand == "right" ? margin : width -. w -. margin
  let y = margin
  let mid = y +. (h -. 18.) /. 2. +. 2.
  let inset = 22. +. value /. 2.
  <g>
    <rect x={number(x)} y={number(y)} width={number(w)} height={number(h)} rx="8" fill="#fff" stroke="#d9d9d9" />
    <line
      x1={number(x +. Math.min(inset, w /. 2.))}
      y1={number(mid)}
      x2={number(x +. Math.max(w -. inset, w /. 2.))}
      y2={number(mid)}
      stroke="#000"
      strokeWidth={number(value)}
      strokeLinecap="round"
      strokeOpacity={Float.toString(opacity)}
    />
    <text x={number(x +. w /. 2.)} y={number(y +. h -. 10.)} textAnchor="middle" fontSize="12px" fontFamily="ui-monospace, monospace">
      {React.string(`width ${Float.toString(value)} · ${Float.toString(Math.round(opacity *. 100.))}%`)}
    </text>
  </g>
}

let swatch = (
  color: Color.t,
  ~alpha: float,
  ~origin: Rings.spot,
  ~hand: string,
  ~stage: Browser.rect,
  ~width: float,
  ~opacity: float,
) => {
  let x = Rings.clamp(origin.x +. (hand == "right" ? -190. : 190.), 38., stage.width -. 90.)
  let y = Rings.clamp(origin.y +. (origin.y > stage.height /. 2. ? -170. : 170.), 30., stage.height -. 30.)
  let shown = Color.css(color)
  <g>
    <rect x={number(x -. 30.)} y={number(y -. 22.)} width="120" height="44" rx="22" fill="rgba(255,255,255,0.92)" />
    <circle
      cx={number(x -. 8.)}
      cy={number(y)}
      r="16"
      fill=shown
      fillOpacity={Float.toString(alpha)}
      stroke="#fff"
      strokeWidth="2"
    />
    <path
      d={`M${number(x +. 22.)} ${number(y +. 4.)}Q${number(x +. 45.)} ${number(y -. 10.)} ${number(x +. 74.)} ${number(y +. 2.)}`}
      fill="none"
      stroke=shown
      strokeWidth={number(width)}
      strokeLinecap="round"
      strokeOpacity={Float.toString(alpha *. opacity)}
    />
  </g>
}

@react.component
let make = leaf((~pad: Pad.t) => {
  let root = React.useRef(Nullable.null)
  switch pad.menu {
  | None => <svg className="scribble__layer scribble__rings" ref={ReactDOM.Ref.domRef(root)} />
  | Some(menu) => {
      let settings = pad.settings
      let stage = switch root.current->Nullable.toOption {
      | Some(element) => element->Browser.rect
      | None => {left: 0., top: 0., width: 1000., height: 800.}
      }
      let c = menu.center
      let hand = settings.hand
      let inked = menu.entered != None
      let flower = Rings.isFlower(menu.page)
      let items = Rings.itemsOf(menu.page)
      let (family, palette) = Pad.paletteOf(settings)
      let context = Pad.context(pad)
      let current = pad.settings.lane
      let colors = Pad.colorsOf(palette, pad)
      let cells =
        items
        ->Array.mapWithIndex((_, index) => {
          let on = menu.lane == Some(index)
          let item = Rings.itemOf(menu.page, index, ~hand)
          let key = index->Int.toString
          switch item {
          | None => React.null
          | Some(Hue(hue)) =>
            wedge(
              key,
              index,
              c,
              Color.css(colors->Array.getUnsafe(hue)),
              ~ring=?on ? Some("#000") : None,
              ~opacity=?family.transparent ? Some(Rings.wash) : None,
            )
          | Some(Slot(slot)) =>
            wedge(
              key,
              index,
              c,
              Color.css(context.slots->Array.getUnsafe(slot)),
              ~ring=?on || (pad.settings.tool != "eraser" && slot == current) ? Some("#000") : None,
              ~opacity=context.alphas->Array.get(slot)->Option.getOr(1.),
            )
          | Some(item) => {
              let at = flower
                ? Rings.add(c, Rings.scale(Rings.compassDir(index), Rings.hop))
                : Rings.add(c, Rings.scale(Rings.laneDir(index), (Rings.wedgeInner +. Rings.wedgeOuter) /. 2.))
              let look = lookOf(item, pad)
              <g key style={{opacity: look.idle == Some(true) ? "0.35" : "1"}}>
                {flower
                  ? hexagon(
                      "shape",
                      at,
                      Rings.cell +. 0.4,
                      look.fill->Option.getOr("#fff"),
                      ~ring=on || look.active == Some(true) ? "#000" : "#d9d9d9",
                    )
                  : wedge("shape", index, c, "#ece9e2", ~ring=?on ? Some("#000") : None)}
                {look.name == ""
                  ? React.null
                  : <g transform={`translate(${number(at.x)} ${number(at.y)})`}>
                      {icon(look.name, ~ink=look.ink->Option.getOr("#000"), ())}
                    </g>}
              </g>
            }
          }
        })
      let inkShown = switch (settings.design, pad.settings.picked) {
      | ("compass", Some({color, cell})) =>
        switch cell {
        | Some((f, p, place)) => {
            let palette = (Palette.families->Array.getUnsafe(f)).palettes->Array.getUnsafe(p)
            Pad.colorsOf(palette, pad)->Array.getUnsafe(place)
          }
        | None => color
        }
      | _ => context.slots->Array.getUnsafe(pad.settings.lane)
      }
      let inkAlpha = switch (settings.design, pad.settings.picked) {
      | ("compass", Some(_)) => 1.
      | _ => context.alphas->Array.get(pad.settings.lane)->Option.getOr(1.)
      }
      <svg className="scribble__layer scribble__rings" ref={ReactDOM.Ref.domRef(root)}>
        <g opacity={inked ? "0.3" : "1"}>
          {flower ? hexagon("back", c, Rings.cell +. 0.4, "#f4f2ec", ~ring="#d9d9d9") : React.null}
          {cells->React.array}
          {flower
            ? switch menu.lane {
              | Some(lane) if Rings.itemOf(menu.page, lane, ~hand) != None =>
                hexagon(
                  "over",
                  Rings.add(c, Rings.scale(Rings.compassDir(lane), Rings.hop)),
                  Rings.cell,
                  "transparent",
                  ~ring="#000",
                )
              | _ => React.null
              }
            : hexagon("center", c, 18.5, Color.css(inkShown), ~opacity=inkAlpha)}
        </g>
        {switch (menu.entered, menu.widthValue, menu.opacityValue) {
        | (Some(InWidth({trail})), Some(width), Some(opacity)) =>
          <polyline
            points={trail->Array.map(p => `${number(p.x)},${number(p.y)}`)->Array.join(" ")}
            fill="none"
            stroke={Color.css(inkShown)}
            strokeWidth={number(width *. pad.view.zoom)}
            strokeOpacity={Float.toString(inkAlpha *. opacity)}
            strokeLinecap="round"
            strokeLinejoin="round"
          />
        | _ => React.null
        }}
        <Selectors menu settings entered=inked />
        {switch menu.entered {
        | Some(InWidth(_)) =>
          switch (menu.widthValue, menu.opacityValue) {
          | (Some(value), Some(opacity)) => gauge(value, ~opacity, ~hand, ~width=stage.width)
          | _ => React.null
          }
        | Some(_) => {
            let slot = switch menu.entered {
            | Some(InLane({lane})) =>
              switch Rings.itemOf(Lanes, lane, ~hand) {
              | Some(Slot(slot)) => Some(slot)
              | _ => None
              }
            | _ => None
            }
            let color = menu.value->Option.getOr(
              slot->Option.mapOr(inkShown, slot => context.slots->Array.getUnsafe(slot)),
            )
            let alpha = switch (menu.value, slot) {
            | (Some(_), _) => 1.
            | (None, Some(slot)) => context.alphas->Array.get(slot)->Option.getOr(1.)
            | (None, None) => inkAlpha
            }
            let {width, opacity}: Ink.tip =
              slot
              ->Option.flatMap(slot => Pad.tipOf(settings, slot))
              ->Option.getOr({width: settings.width, opacity: settings.opacity})
            swatch(color, ~alpha, ~origin=menu.origin, ~hand, ~stage, ~width, ~opacity)
          }
        | None => React.null
        }}
      </svg>
    }
  }
})
