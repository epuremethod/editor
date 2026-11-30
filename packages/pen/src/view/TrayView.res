open TiliaReact

// The tray in HTML, fixed in the window. A drag changes only the transform
// of its frame. Each well is a leaf that reads only its own well, so a new
// color draws one well again. Under the Board, the board of paint is a
// canvas of its own above the wells: a stroke on it draws no well, and a
// drag does not draw it. The ring of a well is an SVG layer of its own over
// the window. The tray takes its own pointers: the surface never sees them.

let number = Ink.number

let drop = "M0 -8C7 0 6 7 0 7C-6 7 -7 0 0 -8Z"

let hole = (x, y, r) => `M${number(x -. r)} ${number(y)}a${number(r)} ${number(r)} 0 1 0 ${number(2. *. r)} 0a${number(r)} ${number(r)} 0 1 0 ${number(-2. *. r)} 0Z`

/** A painter's palette: a plate with a hole for the thumb and four spots of
 * paint. */
let palette =
  "M0 -9C6.5 -9 10.5 -5 10.5 -0.5C10.5 3.5 8 5 5.5 4.5C3 4 2 5.5 2.8 7.5C3.5 9.3 2 10 0 10C-6 10 -10.5 5.5 -10.5 0C-10.5 -5.5 -6 -9 0 -9Z" ++
  hole(-3.8, 5., 1.9) ++
  hole(-5.5, -1.5, 1.7) ++
  hole(-1.5, -5.3, 1.7) ++
  hole(3.5, -5., 1.7) ++
  hole(6.5, -1., 1.5)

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
  | "clear" => <path d="M-5.5 -5.5L5.5 5.5M5.5 -5.5L-5.5 5.5" fill="none" stroke="currentColor" strokeWidth="1.5" strokeLinecap="round" />
  | "wider" => <path d="M-6 0H6" fill="none" stroke="currentColor" strokeWidth="7" strokeLinecap="round" />
  | "thinner" => <path d="M-7 0H7" fill="none" stroke="currentColor" strokeWidth="1.5" strokeLinecap="round" />
  | "more" => <circle cx="0" cy="0" r="6" fill="currentColor" />
  | "less" => <circle cx="0" cy="0" r="6" fill="currentColor" fillOpacity="0.3" />
  | "dots" =>
    <g>
      {Array.fromInitializer(~length=Tray.dots, index => {
        let a = Int.toFloat(index) *. 2. *. Math.Constants.pi /. Int.toFloat(Tray.dots)
        <circle key={index->Int.toString} cx={number(Math.sin(a) *. 7.)} cy={number(-.Math.cos(a) *. 7.)} r="2.1" fill="currentColor" />
      })->React.array}
    </g>
  | "ring" => <circle cx="0" cy="0" r="6.5" fill="none" stroke="currentColor" strokeWidth="3" />
  | "hexagon" => <polygon points={RingsView.hexPoints({x: 0., y: 0.}, 8.)} fill="currentColor" />
  | "palette" => <path d=palette fill="currentColor" fillRule="evenodd" />
  | "teacher" =>
    <g>
      <path d="M-10 -3L0 -7.5L10 -3L0 1.5Z" fill="currentColor" />
      <path d="M-6 0V4.5C-6 7 6 7 6 4.5V0" fill="none" stroke="currentColor" strokeWidth="1.5" />
      <path d="M9 -3V5" fill="none" stroke="currentColor" strokeWidth="1.2" strokeLinecap="round" />
      <circle cx="9" cy="6" r="1.3" fill="currentColor" />
    </g>
  | "theme" =>
    <g>
      <circle cx="0" cy="0" r="7" fill="none" stroke="currentColor" strokeWidth="1.5" />
      <path d="M0 -7A7 7 0 0 1 0 7Z" fill="currentColor" />
    </g>
  | "strokes" => <path d="M-8 2C-4 -8 2 8 8 -2" fill="none" stroke="currentColor" strokeWidth="1.5" strokeLinecap="round" />
  | "wet" | "refill" | "drop" => <path d=drop fill="currentColor" />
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

/** What a hexagon around the pen shows: a color, or a sign in the one look
 * of the choices, or nothing in that look. */
type face = Paint(Color.t) | Sign(string) | Blank

/** The one form of every choice: the hexagon under the pen, the hexagons
 * glued around it, and the outline of the hexagon at `held`. */
module Hexagons = {
  @react.component
  let make = (
    ~form: Around.t<'a>,
    ~center: face,
    ~faceOf: 'a => face,
    ~held: option<Rings.spot>,
    ~testIdOf: option<'a => string>=?,
  ) => {
    let hexagon = (key, at: Rings.spot, face, testId) => {
      let points = RingsView.hexPoints(at, Rings.cell +. 0.4)
      switch face {
      | Paint(color) => <polygon key dataTestId=?testId points fill={Color.css(color)} />
      | Sign(name) =>
        <g key dataTestId=?testId className={`tray__${Tray.look}${held == Some(at) ? " on" : ""}`}>
          <polygon points />
          <g transform={`translate(${number(at.x -. 12.)} ${number(at.y -. 12.)})`}> {sign(name)} </g>
        </g>
      | Blank => <g key dataTestId=?testId className={`tray__${Tray.look} center`}> <polygon points /> </g>
      }
    }
    <g>
      {hexagon("center", form.center, center, None)}
      {Around.places(form)
      ->Array.mapWithIndex(((item, at), index) =>
        hexagon(index->Int.toString, at, faceOf(item), testIdOf->Option.map(testIdOf => testIdOf(item)))
      )
      ->React.array}
      {switch held {
      | Some(at) => <polygon className="tray__under" points={RingsView.hexPoints(at, Rings.cell -. 1.)} />
      | None => React.null
      }}
    </g>
  }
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
    let well = useComputed(() =>
      Tray.shownWell(pad.tray, index, pad.wells[index]->Option.flatMap(well => well), ~selected=Pad.selects(pad))
    )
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
        | Some(pressure) => <i className={pressure ? "tray__mark tray__mark--right" : "tray__mark tray__mark--left"} />
        | None => React.null
        }}
        {well.drop == None ? React.null : <i className="tray__mark tray__mark--drop" />}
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
  | Water => "water"
  | Drop => "drop"
  }

module Tool = {
  @react.component
  let make = leaf((~pad: Pad.t, ~tool: Tray.tool) => {
    let picking = useComputed(() => Tray.palettesOf(pad.tray, ~hand=pad.settings.hand) != None)
    let (on, idle) = switch tool {
    | Undo => (false, !pad.undoable)
    | Redo => (false, !pad.redoable)
    | Eraser => (pad.settings.tool == "eraser", false)
    | Paint => (pad.settings.tool == "paint", false)
    | Pressure => (pad.settings.pressure, false)
    | Picker => (picking, false)
    | Settings => (pad.panel, false)
    }
    <div
      className={`tray__cell tray__tool${on ? " on" : ""}${idle ? " idle" : ""}`}
      dataTestId={`t:${toolName(tool)}`}
    >
      {sign(Tray.signOf(tool, ~picker=pad.settings.picker))}
    </div>
  })
}

module Extra = {
  @react.component
  let make = leaf((~pad: Pad.t, ~extra: Tray.extra) => {
    let (name, on) = switch extra {
    | Hand => (pad.settings.hand == "left" ? "L" : "R", false)
    | Theme => ("theme", pad.theme == "dark")
    | Water => (pad.settings.paper, pad.settings.paper == "wet")
    | Drop => (pad.settings.drop, false)
    }
    <div className={on ? "tray__cell tray__tool on" : "tray__cell tray__tool"} dataTestId={`x:${extraName(extra)}`}>
      {sign(name)}
    </div>
  })
}

/** The board of paint: one pixel of its canvas for each cell. It reads the
 * paint and its count of changes, and no place. */
module Paint = {
  @react.component
  let make = leaf((~pad: Pad.t) => {
    let canvas = React.useRef(Nullable.null)
    let board = pad.board
    let painted = pad.painted
    React.useEffect2(() => {
      canvas.current->Nullable.toOption->Option.forEach(element =>
        Browser.putsPixels(element, board.rgba, Board.cols, Board.rows)
      )
      None
    }, (board, painted))
    <canvas
      ref={ReactDOM.Ref.domRef(canvas)}
      className="tray__board"
      width={Board.cols->Int.toString}
      height={Board.rows->Int.toString}
      dataTestId="board"
    />
  })
}

/** The cells of the tray. It reads no place, so a drag does not draw it again. */
module Body = {
  @react.component
  let make = leaf((~pad: Pad.t) => {
    let left = useComputed(() => pad.settings.hand == "left")
    let board = useComputed(() => Pad.boardOn(pad))
    let panel = pad.panel
    let grip = <div className="tray__grip" dataTestId="grip"> <i /> <i /> <i /> </div>
    <>
      {left ? grip : React.null}
      <div className="tray__rows">
        {board ? <Paint pad /> : React.null}
        <div className="tray__row">
          {Array.fromInitializer(~length=Tray.cols, index => <Well key={index->Int.toString} pad index />)->React.array}
        </div>
        <div className="tray__row">
          {Array.fromInitializer(~length=Tray.cols, index =>
            <Well key={index->Int.toString} pad index={index + Tray.cols} />
          )->React.array}
        </div>
        <div className="tray__row">
          {Array.fromInitializer(~length=Tray.cols, column =>
            switch Tray.tools->Array.find(tool => Tray.columnOf(tool) == column) {
            | Some(tool) => <Tool key={toolName(tool)} pad tool />
            | None => <div key={`free${column->Int.toString}`} className="tray__cell" />
            }
          )->React.array}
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
  } else if name == "board" {
    Some(Board)
  } else if name->String.startsWith("w") {
    name->String.slice(~start=1)->Int.fromString->Option.map(index => Tray.Well(index))
  } else if name->String.startsWith("p:") {
    Some(Palette(name->String.slice(~start=2)))
  } else if name->String.startsWith("t:") {
    Tray.tools->Array.find(tool => toolName(tool) == name->String.slice(~start=2))->Option.map(tool => Tray.Tool(tool))
  } else {
    [Tray.Hand, Theme, Water, Drop]
    ->Array.find(extra => extraName(extra) == name->String.slice(~start=2))
    ->Option.map(extra => Tray.Extra(extra))
  }

/** The hexagons of the palettes, in the tray so that its pointers reach
 * them. */
module Palettes = {
  @react.component
  let make = leaf((~pad: Pad.t) =>
    switch Tray.palettesOf(pad.tray, ~hand=pad.settings.hand) {
    | None => React.null
    | Some(form) => {
        let at = Pad.trayPlace(pad)
        let top = at.y -. (Pad.boardOn(pad) ? Board.height : 0.)
        let on = Tray.paletteOn(pad.tray)
        <svg className="tray__palettes">
          <g transform={`translate(${number(-.at.x)} ${number(-.top)})`}>
            <Hexagons
              form
              center=Blank
              faceOf={(palette: Tray.palette) => Sign(palette.sign)}
              testIdOf={palette => `p:${palette.picker}`}
              held={Around.places(form)
              ->Array.find(((palette, _)) => on == Some(palette.picker))
              ->Option.map(Pair.second)}
            />
          </g>
        </svg>
      }
    }
  )
}

/** The frame of the tray: its place, and its pointers. */
module Frame = {
  @react.component
  let make = leaf((~pad: Pad.t) => {
    let root = React.useRef(Nullable.null)
    // The window's size, and the first place: the top corner of the pad on
    // the side of the hand that writes.
    let fits = element => {
      let window = Browser.windowSize()
      let box = element->Browser.parent->Browser.rect
      let {width} = Tray.size(~panel=false)
      pad.home = {
        x: pad.settings.hand == "left" ? box.left +. 16. : box.left +. box.width -. width -. 16.,
        y: box.top +. 16.,
      }
      pad.fits({width: window.width, height: window.height})
    }
    // iPadOS may give a small size once, in the app switcher or Split View,
    // and fire no resize after it: the size is read again when the page
    // shows and when a pointer goes down on the tray.
    React.useEffect0(() =>
      root.current
      ->Nullable.toOption
      ->Option.map(element => {
        let fits = () => fits(element)
        fits()
        let unresizes = Browser.windowResizes(fits)
        let unshows = Browser.pageShows(fits)
        () => {
          unresizes()
          unshows()
        }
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
          t: event.timeStamp,
        }
        let down = (event: Browser.pointerEvent) =>
          switch Browser.cellOf(event)->Option.flatMap(cellOf) {
          | None => ()
          | Some(cell) => {
              event->Browser.preventDefault
              try element->Browser.capture(event.pointerId) catch {
              | _ => ()
              }
              fits(element)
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
    // The place is the corner of the wells: the board of paint is above it.
    let at = Pad.trayPlace(pad)
    let top = at.y -. (Pad.boardOn(pad) ? Board.height : 0.)
    <div
      className="tray"
      ref={ReactDOM.Ref.domRef(root)}
      style={{
        transform: `translate3d(${number(at.x)}px, ${number(top)}px, 0)`,
        display: ?(pad.trayHidden ? Some("none") : None),
      }}
    >
      <Body pad />
      <Palettes pad />
    </div>
  })
}

/** The line of a width in its box, with its width and its opacity, at the
 * zoom of the page. */
let lining = (pad: Pad.t, {width, opacity} as line: Tray.line, ~stroke) => {
  let zoom = pad.view.zoom
  let {x, y: top, w, h} = Tray.lineBox(line, ~window=pad.window, ~hand=pad.settings.hand, ~zoom)
  let shown = Tray.shownWidth(line, ~zoom)
  let at: Tray.spot = {x: x +. w /. 2., y: top +. h /. 2. -. 7.}
  let inset = Math.min(22. +. shown /. 2., w /. 2.)
  <g className="tray__lining">
    <rect x={number(x)} y={number(top)} width={number(w)} height={number(h)} rx="8" />
    <line
      x1={number(x +. inset)}
      y1={number(at.y)}
      x2={number(x +. w -. inset +. 0.01)}
      y2={number(at.y)}
      stroke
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

/** The ring of a well, over the window: the ring of color, or the hexagons
 * of All colors, or the hexagons of the tools and the line of a change. A
 * hold on the eraser shows the line of its width. */
module Ring = {
  @react.component
  let make = leaf((~pad: Pad.t) =>
    switch (pad.tray, Tray.menuOf(pad.tray)) {
    | (Sizing({line}), _) => <svg className="tray__ring"> {lining(pad, line, ~stroke="var(--pen-text)")} </svg>
    | (_, None) => React.null
    | (_, Some(menu)) => {
        let hand = pad.settings.hand
        let well = Pad.wellOf(pad, menu.well)
        let swatch = (value: option<Color.t>) =>
          switch value {
          | Some(color) => {
              let x = Rings.clamp(menu.origin.x +. (hand == "left" ? 190. : -190.), 30., pad.window.width -. 30.)
              let y = Rings.clamp(menu.origin.y -. menu.way *. 30., 30., pad.window.height -. 30.)
              <circle className="tray__swatch" cx={number(x)} cy={number(y)} r="18" fill={Color.css(color)} />
            }
          | None => React.null
          }
        let body = switch menu.phase {
        | Coloring({ring}) =>
          <>
            <RingsView.RingSlices
              ring
              gaps=pad.settings.gaps
              peek=None
              memoKey={`${number(ring.reach)}:${Color.hex(ring.base)}:${Rings.paramName(ring.param)}:${number(ring.apex.x)},${number(ring.apex.y)}:${number(ring.dir.x)},${number(ring.dir.y)}:${number(ring.sense)}`}
            />
            {switch Tray.swatch(menu) {
            | Some((at, color)) =>
              <circle className="tray__swatch" cx={number(at.x)} cy={number(at.y)} r="16" fill={Color.css(color)} />
            | None => React.null
            }}
          </>
        | Hexagons({groups, value}) => {
            let top = groups->Array.getUnsafe(groups->Array.length - 1)
            let form = Tray.colorsAround(top)
            <>
              <Hexagons
                form
                center={Paint(top.color)}
                faceOf={color => Paint(color)}
                held={Around.at(form, menu.at)->Option.map(Pair.second)}
              />
              {swatch(value)}
            </>
          }
        | Tools({form}) =>
          <Hexagons
            form
            center=Blank
            faceOf={choice => Sign(Tray.choiceSign(choice))}
            held={Around.at(form, menu.at)->Option.map(Pair.second)}
          />
        | Lining(line) =>
          lining(
            pad,
            line,
            ~stroke=Pad.selects(pad)
              ? cssOf(pad, Pad.trayPen(pad).color)
              : well->Option.flatMap(well => well.color)->Option.mapOr("var(--pen-text)", color => cssOf(pad, color)),
          )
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
