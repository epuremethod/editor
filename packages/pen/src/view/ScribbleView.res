open TiliaReact

// The pad on the screen: one SVG under one transform, the pointer events
// sent to the pad, the selection with its delete sign, and the settings. A
// host hears the raw events, and adds its own signs and settings rows.

let number = Ink.number

/** One stroke, fitted once the pen lifted. It renders again only when its
 * points or the settings change. */
module Stroke = {
  @react.component
  let make = leaf((~stroke: Pad.stroke, ~pad: Pad.t) => {
    let settings = pad.settings
    <path
      className="ink ink--line"
      d={stroke.raw->Ink.drawn(settings, ~lifted=true)}
      strokeWidth={number(settings.width)}
    />
  })
  let make = React.memo(make)
}

/** The stroke the pen draws now, exactly where the pen goes: the only one
 * that renders while it moves. */
module Live = {
  @react.component
  let make = leaf((~pad: Pad.t) =>
    switch pad.live {
    | Some(stroke) =>
      <path
        className="ink ink--line"
        d={stroke.raw->Array.copy->Ink.drawn(pad.settings, ~lifted=false)}
        strokeWidth={number(pad.settings.width)}
      />
    | None => React.null
    }
  )
}

/** A dashed box around the selection, and the sign that deletes it. */
/** The finger's loop while it circles what it selects. */
module Scrub = {
  @react.component
  let make = leaf((~pad: Pad.t) =>
    switch pad.scrub {
    | [] | [_] => React.null
    | path => {
        let view = pad.view
        let points =
          path
          ->Array.map(point =>
            `${number((point.x -. view.x) *. view.zoom)},${number(
                (point.y -. view.y) *. view.zoom,
              )}`
          )
          ->Array.join(" ")
        <svg className="scribble__layer">
          <polyline className="scrub" points />
        </svg>
      }
    }
  )
}

module Selection = {
  @react.component
  let make = leaf((~pad: Pad.t) => {
    let selected = pad.strokes->Array.filter(stroke => pad.selection->Array.includes(stroke.Pad.id))
    switch selected {
    | [] => <Scrub pad />
    | _ => {
        let box = selected->Array.flatMap(stroke => stroke.raw)->Ink.bounds
        let margin = 8. /. pad.view.zoom
        let view = pad.view
        let right = (box.right +. margin -. view.x) *. view.zoom
        let top = (box.top -. margin -. view.y) *. view.zoom
        <>
          <Scrub pad />
          <svg className="scribble__layer">
            <rect
              className="selection"
              x={number((box.left -. margin -. view.x) *. view.zoom)}
              y={number(top)}
              width={number((box.right -. box.left +. 2. *. margin) *. view.zoom)}
              height={number((box.bottom -. box.top +. 2. *. margin) *. view.zoom)}
            />
          </svg>
          <button
            className="sign sign--delete"
            style={{left: `${number(right)}px`, top: `${number(top)}px`}}
            onPointerDown={event => ReactEvent.Pointer.stopPropagation(event)}
            onClick={_ => pad.deletes()}
          >
            <Icon svg=Icon.delete />
          </button>
        </>
      }
    }
  })
}

/** The strokes under the view's transform. */
module Strokes = {
  @react.component
  let make = leaf((~pad: Pad.t) => {
    let view = pad.view
    <svg className="scribble__layer">
      <g
        transform={`scale(${number(view.zoom)}) translate(${number(-.view.x)} ${number(-.view.y)})`}
      >
        {pad.strokes->Array.map(stroke => <Stroke key=stroke.id stroke pad />)->React.array}
        <Live pad />
      </g>
    </svg>
  })
}

module Slider = {
  @react.component
  let make = (
    ~label,
    ~value: float,
    ~min: float,
    ~max: float,
    ~step: float,
    ~sets: float => unit,
  ) =>
    <label className="setting">
      <span> {React.string(label)} </span>
      <input
        type_="range"
        min={min->Float.toString}
        max={max->Float.toString}
        step
        value={value->Float.toString}
        onChange={event =>
          (event->ReactEvent.Form.target)["value"]->Float.fromString->Option.forEach(sets)}
      />
      <b> {React.string(number(value))} </b>
    </label>
}

/** The settings: sliders and words, so I need no keyboard. */
module Settings = {
  @react.component
  let make = leaf((~pad: Pad.t, ~rows: React.element) => {
    let settings = pad.settings
    let sets = pad.sets
    let choice = (current, value, label, chooses) =>
      <button className={current ? "word on" : "word"} onClick={_ => chooses(value)}>
        {React.string(label)}
      </button>
    <section
      className="settings" onPointerDown={event => ReactEvent.Pointer.stopPropagation(event)}
    >
      <div className="setting">
        <span> {React.string("ink")} </span>
        <span className="words">
          {Ink.modes
          ->Array.map(mode =>
            <React.Fragment key=mode>
              {choice(settings.mode == mode, mode, mode, mode => sets({...settings, mode}))}
            </React.Fragment>
          )
          ->React.array}
        </span>
      </div>
      {settings.mode == "window"
        ? <>
            <Slider
              label="tolerance"
              value=settings.tolerance
              min=0.1
              max=4.
              step=0.1
              sets={tolerance => sets({...settings, tolerance})}
            />
            <Slider
              label="window"
              value=settings.window
              min=6.
              max=60.
              step=2.
              sets={window => sets({...settings, window})}
            />
          </>
        : React.null}
      <Slider
        label="width"
        value=settings.width
        min=0.5
        max=6.
        step=0.1
        sets={width => sets({...settings, width})}
      />
      <div className="setting">
        <span> {React.string("theme")} </span>
        <span className="words">
          {Ink.themes
          ->Array.map(theme =>
            <React.Fragment key=theme>
              {choice(settings.theme == theme, theme, theme, theme => sets({...settings, theme}))}
            </React.Fragment>
          )
          ->React.array}
        </span>
      </div>
      rows
    </section>
  })
}

/** The dots of the paper follow the view. */
module Paper = {
  @react.component
  let make = leaf((~pad: Pad.t, ~children) => {
    let view = pad.view
    let size = 22. *. view.zoom
    <div
      className="scribble__paper"
      style={{
        backgroundSize: `${number(size)}px ${number(size)}px`,
        backgroundPosition: `${number(-.view.x *. view.zoom)}px ${number(-.view.y *. view.zoom)}px`,
      }}
    >
      children
    </div>
  })
}

/** `onEvent` hears each pointer event the browser sends, and `onPoint` each
 * point read from it, a coalesced one included, before the pad drops a
 * repeat. `tools` draws over the surface, and `rows` ends the settings. */
@react.component
let make = leaf((
  ~pad: Pad.t,
  ~onEvent: (string, Browser.pointerEvent) => unit=(_, _) => (),
  ~onPoint: (string, Browser.pointerEvent, Gesture.pointer) => unit=(_, _, _) => (),
  ~tools: React.element=React.null,
  ~rows: React.element=React.null,
) => {
  let surface = React.useRef(Nullable.null)
  // The listeners are set once, so they read the host's latest callbacks.
  let hears = React.useRef((onEvent, onPoint))
  hears.current = (onEvent, onPoint)
  let onEvent = (name, event) => {
    let (onEvent, _) = hears.current
    onEvent(name, event)
  }
  let onPoint = (name, event, at) => {
    let (_, onPoint) = hears.current
    onPoint(name, event, at)
  }
  let (open_, opens) = React.useState(() => false)

  React.useEffect1(() => {
    Browser.setTheme(pad.settings.theme)
    None
  }, [pad.settings.theme])

  // Native listeners: not passive, so the iPad does not scroll, zoom or
  // select; and the pen's coalesced events, for a smooth line.
  React.useEffect0(() =>
    surface.current
    ->Nullable.toOption
    ->Option.map(
      element => {
        let pointer = (event: Browser.pointerEvent): Gesture.pointer => {
          let origin = element->Browser.rect
          {
            id: event.pointerId,
            kind: event.pointerType == "touch" ? Touch : Pen,
            x: event.clientX -. origin.left,
            y: event.clientY -. origin.top,
            pressure: event.pointerType == "mouse" ? 0.5 : event.pressure,
          }
        }
        // Safari's coalesced events overlap: each batch repeats the last
        // points of the batch before. A move counts only if it is newer than
        // the last event of its pointer.
        let latest = Dict.make()
        let newer = (event: Browser.pointerEvent) => {
          let key = event.pointerId->Int.toString
          switch latest->Dict.get(key) {
          | Some(before) if event.timeStamp <= before => false
          | _ => {
              latest->Dict.set(key, event.timeStamp)
              true
            }
          }
        }
        // A pointer that went down on a control is the control's, until it lifts.
        let controls: Set.t<int> = Set.make()
        let down = (event: Browser.pointerEvent) =>
          if Browser.onControl(event) {
            controls->Set.add(event.pointerId)
          } else {
            latest->Dict.set(event.pointerId->Int.toString, event.timeStamp)
            onEvent("down", event)
            event->Browser.preventDefault
            try element->Browser.capture(event.pointerId) catch {
            | _ => ()
            }
            let at = pointer(event)
            onPoint("down", event, at)
            pad.takes(Down(at))
          }
        let move = (event: Browser.pointerEvent) =>
          if !(controls->Set.has(event.pointerId)) {
            onEvent("move", event)
            event->Browser.preventDefault
            event
            ->Browser.coalesced
            ->Array.forEach(
              one => {
                let at = pointer(one)
                // The recording keeps every event, repeats too: the replay drops
                // them the same way.
                onPoint("move", one, at)
                if newer(one) {
                  pad.takes(Move(at))
                }
              },
            )
          }
        let up = (event: Browser.pointerEvent) =>
          if controls->Set.delete(event.pointerId) {
            ()
          } else {
            onEvent("up", event)
            event->Browser.preventDefault
            let at = pointer(event)
            onPoint("up", event, at)
            pad.takes(Up(at))
          }
        let cancel = (event: Browser.pointerEvent) =>
          if controls->Set.delete(event.pointerId) {
            ()
          } else {
            onEvent("cancel", event)
            let at = pointer(event)
            onPoint("cancel", event, at)
            pad.takes(Cancel(at))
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
      },
    )
  )

  <main className="scribble">
    <div className="scribble__surface" ref={ReactDOM.Ref.domRef(surface)}>
      <Paper pad>
        <Strokes pad />
        <Selection pad />
      </Paper>
    </div>
    <button
      className={open_ ? "sign sign--settings on" : "sign sign--settings"}
      onClick={_ => opens(v => !v)}
    >
      <Icon svg=Icon.settings />
    </button>
    tools
    {open_ ? <Settings pad rows /> : React.null}
  </main>
})
