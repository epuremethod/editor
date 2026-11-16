open TiliaReact

// The tray in HTML, fixed in the window. A drag changes only the transform
// of its frame. Each well is a leaf that reads only its own well, so a new
// color draws one well again. The ring of a well is an SVG layer of its own
// over the window. The tray takes its own pointers: the surface never sees
// them.

let number = Ink.number

let drop = "M0 -8C7 0 6 7 0 7C-6 7 -7 0 0 -8Z"

/** The signs of the tray, 24 px wide, in the current color. */
let sign = (name: string) => {
  let body = switch name {
  | "undo" | "redo" =>
    <g transform={name == "redo" ? "scale(-1 1)" : ""}>
      <path d="M-5.7 -0.85A6 6 0 1 1 -2 6.2" fill="none" stroke="currentColor" strokeWidth="1.5" strokeLinecap="round" />
      <path d="M-9.5 -3.5L-2.5 -4L-6 2.5Z" fill="currentColor" />
    </g>
  | "eraser" =>
    <g transform="rotate(-45)">
      <rect x="-7" y="-4" width="7" height="8" fill="currentColor" />
      <rect x="-7" y="-4" width="14" height="8" fill="none" stroke="currentColor" strokeWidth="1.5" />
    </g>
  | "paint" =>
    <g transform="rotate(-45)">
      <rect x="-9" y="-1.25" width="9" height="2.5" fill="currentColor" />
      <circle cx="4" cy="0" r="5" fill="currentColor" />
    </g>
  | "pressure on" => <path d="M-8 0Q0 -1 8 -4L8 4Q0 1 -8 0Z" fill="currentColor" />
  | "pressure off" => <rect x="-8" y="-1.5" width="16" height="3" fill="currentColor" />
  | "clear" => <path d="M-5.5 -5.5L5.5 5.5M5.5 -5.5L-5.5 5.5" fill="none" stroke="currentColor" strokeWidth="1.5" strokeLinecap="round" />
  | "line" => <path d="M-7 0H7" fill="none" stroke="currentColor" strokeWidth="5" strokeLinecap="round" />
  | "more" =>
    <g>
      {Array.fromInitializer(~length=8, index => {
        let a = Int.toFloat(index) *. Math.Constants.pi /. 4.
        <circle key={index->Int.toString} cx={number(Math.cos(a) *. 7.)} cy={number(Math.sin(a) *. 7.)} r="1.9" fill="currentColor" />
      })->React.array}
    </g>
  | "settings" =>
    <g>
      <path d="M-8 -5H8M-8 0H8M-8 5H8" fill="none" stroke="currentColor" strokeWidth="1.5" strokeLinecap="round" />
      <circle cx="-3" cy="-5" r="2.2" fill="currentColor" />
      <circle cx="4" cy="0" r="2.2" fill="currentColor" />
      <circle cx="-1" cy="5" r="2.2" fill="currentColor" />
    </g>
  | "smooth" => <circle cx="0" cy="0" r="6.5" fill="currentColor" />
  | "hexagons" => <polygon points="7.5,0 3.75,6.5 -3.75,6.5 -7.5,0 -3.75,-6.5 3.75,-6.5" fill="none" stroke="currentColor" strokeWidth="1.5" />
  | "theme" =>
    <g>
      <circle cx="0" cy="0" r="7" fill="none" stroke="currentColor" strokeWidth="1.5" />
      <path d="M0 -7A7 7 0 0 1 0 7Z" fill="currentColor" />
    </g>
  | "strokes" => <path d="M-8 2C-4 -8 2 8 8 -2" fill="none" stroke="currentColor" strokeWidth="1.5" strokeLinecap="round" />
  | "wet" | "refill" => <path d=drop fill="currentColor" />
  | "clean" => <path d=drop fill="none" stroke="currentColor" strokeWidth="1.5" />
  | "keep" =>
    <g>
      <path d=drop fill="none" stroke="currentColor" strokeWidth="1.5" />
      <path d="M-6 2H6V8H-6Z" fill="currentColor" />
    </g>
  | letter =>
    <text x="0" y="1" textAnchor="middle" dominantBaseline="middle" fontSize="15px" fontWeight="700" fontFamily="ui-monospace, monospace" fill="currentColor">
      {React.string(letter)}
    </text>
  }
  <svg viewBox="-12 -12 24 24" width="24" height="24" ariaHidden=true> body </svg>
}

/** A color of the tray for CSS: the text color follows the page. */
let cssOf = (pad: Pad.t, color: string) => color == Tray.text ? "var(--pen-text)" : Ink.opaque(Pad.shownColor(pad, color))

module Well = {
  @react.component
  let make = leaf((~pad: Pad.t, ~index: int) => {
    let teacher = useComputed(() =>
      Pad.fixed(pad, index) ? Some(index < 5 ? Pad.shownColor(pad, Tray.teacher(index)) : "") : None
    )
    let on = useComputed(() =>
      Pad.fixed(pad, index)
        ? pad.settings.tool != "eraser" && pad.settings.color == Tray.teacher(index)
        : Pad.hasWell(pad, index)
    )
    let well = pad.wells[index]->Option.flatMap(well => well)
    let half = Tray.side /. 2.
    let content = switch teacher {
    | Some("") => React.null
    | Some(color) => <i className="tray__square" style={{backgroundColor: Ink.opaque(color)}} />
    | None =>
      switch (Tray.picture(well), well) {
      | (Square(color), _) => <i className="tray__square" style={{backgroundColor: cssOf(pad, color)}} />
      | ((Diagonal | Horizontal(_)) as picture, Some({width} as well)) => {
          let thick = Tray.thickness(width)
          let inset = 7. +. thick /. 2.
          let (slant, color) = switch picture {
          | Horizontal(color) => (0., cssOf(pad, color))
          | _ => (half -. inset, "currentColor")
          }
          <>
            <svg className="tray__line" viewBox="0 0 36 36" width="36" height="36" ariaHidden=true>
              <line
                x1={number(inset)}
                y1={number(half +. slant)}
                x2={number(Tray.side -. inset)}
                y2={number(half -. slant)}
                stroke=color
                strokeWidth={number(thick)}
                strokeOpacity={number(Tray.opacityOf(well))}
                strokeLinecap="round"
              />
            </svg>
            <b className="tray__number"> {React.string(Tray.short(width))} </b>
          </>
        }
      | _ => <i className="tray__dot" />
      }
    }
    let signs = switch (teacher, well) {
    | (None, Some(well)) =>
      <>
        {switch well.pressure {
        | Some(pressure) => <span className="tray__sign tray__sign--left"> {sign(pressure ? "pressure on" : "pressure off")} </span>
        | None => React.null
        }}
        {switch well.drop {
        | Some(drop) => <span className="tray__sign tray__sign--right"> {sign(drop)} </span>
        | None => React.null
        }}
      </>
    | _ => React.null
    }
    <div className={on ? "tray__cell on" : "tray__cell"} dataTestId={`w${index->Int.toString}`}>
      content
      signs
    </div>
  })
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

let extraName = (extra: Tray.extra) =>
  switch extra {
  | Hand => "hand"
  | Theme => "theme"
  | Form => "form"
  | Water => "water"
  | Drop => "drop"
  }

module Tool = {
  @react.component
  let make = leaf((~pad: Pad.t, ~tool: Tray.tool) => {
    let (name, on, idle) = switch tool {
    | Undo => ("undo", false, !pad.undoable)
    | Redo => ("redo", false, !pad.redoable)
    | Eraser => ("eraser", pad.settings.tool == "eraser", false)
    | Paint => ("paint", pad.settings.tool == "paint", false)
    | Pressure => ("pressure on", pad.settings.pressure, false)
    | Picker => (pad.settings.picker, false, false)
    | Settings => ("settings", pad.panel, false)
    }
    <div
      className={`tray__cell tray__tool${on ? " on" : ""}${idle ? " idle" : ""}`}
      dataTestId={`t:${toolName(tool)}`}
    >
      {sign(name)}
    </div>
  })
}

module Extra = {
  @react.component
  let make = leaf((~pad: Pad.t, ~extra: Tray.extra) => {
    let (name, on) = switch extra {
    | Hand => (pad.settings.hand == "left" ? "L" : "R", false)
    | Form => (pad.settings.form, false)
    | Theme => ("theme", pad.theme == "dark")
    | Water => (pad.settings.paper, pad.settings.paper == "wet")
    | Drop => (pad.settings.drop, false)
    }
    <div className={on ? "tray__cell tray__tool on" : "tray__cell tray__tool"} dataTestId={`x:${extraName(extra)}`}>
      {sign(name)}
    </div>
  })
}

/** The cells of the tray. It reads no place, so a drag does not draw it again. */
module Body = {
  @react.component
  let make = leaf((~pad: Pad.t) => {
    let left = useComputed(() => pad.settings.hand == "left")
    let panel = pad.panel
    let grip = <div className="tray__grip" dataTestId="grip"> <i /> <i /> <i /> </div>
    <>
      {left ? grip : React.null}
      <div className="tray__rows">
        <div className="tray__row">
          {Array.fromInitializer(~length=Tray.cols, index => <Well key={index->Int.toString} pad index />)->React.array}
        </div>
        <div className="tray__row">
          {Array.fromInitializer(~length=Tray.cols, index =>
            <Well key={index->Int.toString} pad index={index + Tray.cols} />
          )->React.array}
        </div>
        <div className="tray__row">
          {Tray.tools->Array.map(tool => <Tool key={toolName(tool)} pad tool />)->React.array}
        </div>
        {panel
          ? <div className="tray__row">
              {Tray.extras(~wet=pad.wet, ~themeSwitch=pad.themeSwitch)
              ->Array.map(extra => <Extra key={extraName(extra)} pad extra />)
              ->React.array}
            </div>
          : React.null}
      </div>
      {left ? React.null : grip}
    </>
  })
  let make = React.memo(make)
}

let cellOf = (name: string): option<Tray.cell> =>
  if name == "grip" {
    Some(Grip)
  } else if name->String.startsWith("w") {
    name->String.slice(~start=1)->Int.fromString->Option.map(index => Tray.Well(index))
  } else if name->String.startsWith("t:") {
    Tray.tools->Array.find(tool => toolName(tool) == name->String.slice(~start=2))->Option.map(tool => Tray.Tool(tool))
  } else {
    [Tray.Hand, Theme, Form, Water, Drop]
    ->Array.find(extra => extraName(extra) == name->String.slice(~start=2))
    ->Option.map(extra => Tray.Extra(extra))
  }

/** The frame of the tray: its place, and its pointers. */
module Frame = {
  @react.component
  let make = leaf((~pad: Pad.t) => {
    let root = React.useRef(Nullable.null)
    // The window's size, and the first place: the top corner of the pad on
    // the side of the hand that writes.
    React.useEffect0(() =>
      root.current
      ->Nullable.toOption
      ->Option.map(element => {
        let fits = () => {
          let window = Browser.windowSize()
          let box = element->Browser.parent->Browser.rect
          let {width} = Tray.size(~panel=false)
          pad.home = {
            x: pad.settings.hand == "left" ? box.left +. 16. : box.left +. box.width -. width -. 16.,
            y: box.top +. 16.,
          }
          pad.fits({width: window.width, height: window.height})
        }
        fits()
        Browser.windowResizes(fits)
      })
    )
    React.useEffect0(() =>
      root.current
      ->Nullable.toOption
      ->Option.map(element => {
        let timers = Dict.make()
        let stops = (id: int) => {
          let key = id->Int.toString
          timers->Dict.get(key)->Option.forEach(stop => stop())
          timers->Dict.delete(key)
        }
        let pointer = (event: Browser.pointerEvent): Tray.pointer => {
          id: event.pointerId,
          kind: event.pointerType == "touch" ? Touch : Pen,
          x: event.clientX,
          y: event.clientY,
        }
        let down = (event: Browser.pointerEvent) =>
          switch Browser.cellOf(event)->Option.flatMap(cellOf) {
          | None => ()
          | Some(cell) => {
              event->Browser.preventDefault
              try element->Browser.capture(event.pointerId) catch {
              | _ => ()
              }
              let at = pointer(event)
              let id = at.id
              stops(id)
              pad.trays(Down(at, cell))
              // The hold, then the repeats of undo while its cell is held.
              let held = setTimeout(() => {
                pad.trays(Held(id))
                let repeat = setInterval(() => pad.trays(Again(id)), Tray.again)
                timers->Dict.set(id->Int.toString, () => clearInterval(repeat))
              }, Tray.holdOf(cell, at.kind))
              timers->Dict.set(id->Int.toString, () => clearTimeout(held))
            }
          }
        let move = (event: Browser.pointerEvent) => {
          event->Browser.preventDefault
          pad.trays(Move(pointer(event)))
        }
        let up = (event: Browser.pointerEvent) => {
          stops(event.pointerId)
          pad.trays(Up(pointer(event)))
        }
        let cancel = (event: Browser.pointerEvent) => {
          stops(event.pointerId)
          pad.trays(Cancel(pointer(event)))
        }
        let unblocks = Browser.blocksGestures(element)
        element->Browser.listen("pointerdown", down, {"passive": false})
        element->Browser.listen("pointermove", move, {"passive": false})
        element->Browser.listen("pointerup", up, {"passive": false})
        element->Browser.listen("pointercancel", cancel, {"passive": false})
        () => {
          unblocks()
          element->Browser.unlisten("pointerdown", down)
          element->Browser.unlisten("pointermove", move)
          element->Browser.unlisten("pointerup", up)
          element->Browser.unlisten("pointercancel", cancel)
        }
      })
    )
    let at = Pad.trayPlace(pad)
    <div
      className="tray"
      ref={ReactDOM.Ref.domRef(root)}
      style={{
        transform: `translate3d(${number(at.x)}px, ${number(at.y)}px, 0)`,
        display: ?(pad.trayHidden ? Some("none") : None),
      }}
    >
      <Body pad />
    </div>
  })
}

/** The ring of a well, over the window: the rings of color, the three
 * discs, the line of Line and the options of More. The discs contrast with
 * the page, so the eye finds them at once. */
module Ring = {
  @react.component
  let make = leaf((~pad: Pad.t) =>
    switch Tray.menuOf(pad.tray) {
    | None => React.null
    | Some(menu) => {
        let dark = pad.theme == "dark"
        let hand = pad.settings.hand
        let well = Pad.wellOf(pad, menu.well)
        let colorOf = (choice: Tray.choice) =>
          switch (choice, dark) {
          | (Clear, false) => "#ff7d6e"
          | (Clear, true) => "#c2261b"
          | (More, false) => "#8fc4ff"
          | (More, true) => "#1b57c4"
          | (Line, _) => "var(--bg)"
          }
        let placed = (at: Rings.spot, child) =>
          <g transform={`translate(${number(at.x)} ${number(at.y)})`}> child </g>
        let body = switch menu.phase {
        | Coloring({rings, value, on}) => {
            let last = rings->Array.length - 1
            <>
              {rings
              ->Array.mapWithIndex((ring, index) =>
                <g key={index->Int.toString} opacity={index == last ? "1" : "0.3"}>
                  <RingsView.RingSlices
                    ring
                    form=pad.settings.form
                    gaps=pad.settings.gaps
                    peek=None
                    memoKey={`${index->Int.toString}:${number(ring.reach)}:${pad.settings.form}:${Color.hex(ring.base)}`}
                  />
                </g>
              )
              ->React.array}
              {last == 0
                ? menu.discs
                  ->Array.map(((choice, at)) => {
                    let name = switch choice {
                    | Clear => "clear"
                    | Line => "line"
                    | More => "more"
                    }
                    <g key=name className={on == Some(choice) ? "tray__disc on" : "tray__disc"} style={{color: colorOf(choice)}}>
                      <circle cx={number(at.x)} cy={number(at.y)} r={number(Tray.disc +. (on == Some(choice) ? 2. : 0.))} />
                      {placed(at, <g transform="translate(-12 -12)"> {sign(name)} </g>)}
                    </g>
                  })
                  ->React.array
                : React.null}
              {switch value {
              | Some(color) => {
                  let x = Rings.clamp(menu.origin.x +. (hand == "left" ? 190. : -190.), 30., pad.window.width -. 30.)
                  let y = Rings.clamp(menu.origin.y -. menu.way *. 30., 30., pad.window.height -. 30.)
                  <circle className="tray__swatch" cx={number(x)} cy={number(y)} r="18" fill={Color.css(color)} />
                }
              | None => React.null
              }}
            </>
          }
        | Lining({at, width, opacity}) => {
            let shown = Math.min(width, 200.)
            let w = Math.max(132., shown +. 60.)
            let h = Math.max(62., shown +. 44.)
            let top = at.y -. (h -. 18.) /. 2. -. 2.
            let inset = Math.min(22. +. shown /. 2., w /. 2.)
            <g className="tray__lining">
              <rect x={number(at.x -. w /. 2.)} y={number(top)} width={number(w)} height={number(h)} rx="8" />
              <line
                x1={number(at.x -. w /. 2. +. inset)}
                y1={number(at.y)}
                x2={number(at.x +. w /. 2. -. inset +. 0.01)}
                y2={number(at.y)}
                stroke={well->Option.flatMap(well => well.color)->Option.mapOr("var(--pen-text)", color => cssOf(pad, color))}
                strokeWidth={number(shown)}
                strokeOpacity={number(opacity)}
                strokeLinecap="round"
              />
              <text x={number(at.x)} y={number(top +. h -. 10.)} textAnchor="middle">
                {React.string(
                  `width ${Tray.short(width)}${opacity < 1. ? ` · ${Math.round(opacity *. 100.)->Float.toString}%` : ""}`,
                )}
              </text>
            </g>
          }
        | Choosing({center, on}) =>
          <g className="tray__options">
            <polygon points={RingsView.hexPoints(center, Rings.cell +. 0.4)} />
            {Tray.options(~wet=pad.wet)
            ->Array.map(opt => {
              let at = Rings.add(center, Rings.scale(Rings.compassDir(Tray.directionOf(opt, ~hand)), Rings.hop))
              let (name, set) = switch opt {
              | PressureOn => ("pressure on", well->Option.flatMap(well => well.pressure) == Some(true))
              | PressureOff => ("pressure off", well->Option.flatMap(well => well.pressure) == Some(false))
              | Keep => ("keep", well->Option.flatMap(well => well.drop) == Some("keep"))
              | Clean => ("clean", well->Option.flatMap(well => well.drop) == Some("clean"))
              | Refill => ("refill", well->Option.flatMap(well => well.drop) == Some("refill"))
              }
              <g key=name className={`tray__option${set ? " set" : ""}${on == Some(opt) ? " on" : ""}`}>
                <polygon points={RingsView.hexPoints(at, Rings.cell +. 0.4)} />
                {placed(at, <g transform="translate(-12 -12)"> {sign(name)} </g>)}
              </g>
            })
            ->React.array}
          </g>
        }
        <svg className="tray__ring"> body </svg>
      }
    }
  )
}

@react.component
let make = (~pad: Pad.t) =>
  <>
    <Frame pad />
    <Ring pad />
  </>
