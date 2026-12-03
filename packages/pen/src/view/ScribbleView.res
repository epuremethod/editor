open TiliaReact

// The pad on the screen: the ink on one canvas under the page, the
// selection in SVG over it, the tray, and the pointer events sent to the
// pad. A host hears the raw events, and adds its own signs. The host gives
// the theme: `theme`, or the page's own background when it gives none.

let number = Ink.number

/** The area the finger's loop paints while it circles what it selects. A
 * drag that has not chosen to loop paints nothing. */
module Scrub = {
  @react.component
  let make = leaf((~pad: Pad.t) =>
    switch pad.scrub {
    | [] | [_] => React.null
    | _ if pad.hand != Pad.Circling => React.null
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
          <polygon className="scrub" points />
        </svg>
      }
    }
  )
}

/** A dashed box around the selection, the handle that resizes it, and the
 * sign that deletes it. */
module Selection = {
  @react.component
  let make = leaf((~pad: Pad.t) =>
    switch pad.selectionBox {
    | None => <Scrub pad />
    | Some(bare) => {
        let box = Ink.shiftedBox(bare, Pad.shiftOf(pad))
        let margin = Pad.frameMargin /. pad.view.zoom
        let view = pad.view
        let left = (box.left -. margin -. view.x) *. view.zoom
        let top = (box.top -. margin -. view.y) *. view.zoom
        <>
          <svg className="scribble__layer">
            <rect
              className="selection"
              x={number(left)}
              y={number(top)}
              width={number((box.right -. box.left +. 2. *. margin) *. view.zoom)}
              height={number((box.bottom -. box.top +. 2. *. margin) *. view.zoom)}
            />
            <circle className="selection__handle" cx={number(left)} cy={number(top)} r="5" />
          </svg>
          {switch pad.crossAt {
          | Some(at) =>
            <button
              className="sign sign--delete"
              style={{left: `${number(at.x)}px`, top: `${number(at.y)}px`}}
              onPointerDown={event => ReactEvent.Pointer.stopPropagation(event)}
              onClick={_ => pad.deletes()}
            >
              <Icon svg=Icon.delete />
            </button>
          | None => React.null
          }}
        </>
      }
    }
  )
}

/** The eraser's circle, while it touches. */
module Eraser = {
  @react.component
  let make = leaf((~pad: Pad.t) =>
    switch pad.erasing {
    | Some(point) => {
        let view = pad.view
        <svg className="scribble__layer">
          <circle
            className="eraser"
            cx={number((point.x -. view.x) *. view.zoom)}
            cy={number((point.y -. view.y) *. view.zoom)}
            r={number(Math.max(pad.settings.eraser /. 2. *. view.zoom, 3.))}
          />
        </svg>
      }
    | None => React.null
    }
  )
}


/** Another painter of the ink, for a dev page that compares painters: it
 * paints the pad on the canvas, and gives the way to let it go. */
type painting = (Pad.t, ~host: Dom.element, ~canvas: Dom.element) => option<unit => unit>

/** The canvas of the ink, painted by the painter. A browser with no WebGL2
 * shows no ink. */
module Layers = {
  @react.component
  let make = (
    ~pad: Pad.t,
    ~glaze: bool,
    ~dark: bool,
    ~meter: option<Painter.meter>=?,
    ~painter: option<painting>=?,
  ) => {
    let host = React.useRef(Nullable.null)
    let canvas = React.useRef(Nullable.null)
    React.useEffect0(() =>
      switch (host.current->Nullable.toOption, canvas.current->Nullable.toOption) {
      | (Some(host), Some(canvas)) =>
        switch painter {
        | Some(paints) => paints(pad, ~host, ~canvas)
        | None => Painter.make(pad, ~host, ~canvas, ~meter?)->Option.map(painter => () => Painter.dispose(painter))
        }
      | _ => None
      }
    )
    let className = switch (glaze, dark) {
    | (false, _) => "scribble__layers"
    | (true, false) => "scribble__layers scribble__layers--glaze"
    | (true, true) => "scribble__layers scribble__layers--glaze scribble__layers--dark"
    }
    <div className ref={ReactDOM.Ref.domRef(host)}>
      <canvas ref={ReactDOM.Ref.domRef(canvas)} />
    </div>
  }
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

/** The dots of the paper follow the view. */
module Paper = {
  @react.component
  let make = leaf((~pad: Pad.t, ~children) => {
    let view = pad.view
    let size = `calc(var(--paper-dots, 22px) * ${number(view.zoom)})`
    <div
      className="scribble__paper"
      style={{
        backgroundSize: `${size} ${size}`,
        backgroundPosition: `${number(-.view.x *. view.zoom)}px ${number(-.view.y *. view.zoom)}px`,
      }}
    >
      children
    </div>
  })
}

/** The warning to the host when Safari stops the touches, once per page. */
let freezeWarning = "@epure/pen: Safari stopped the touches of this page. A listener that is not passive for touchmove, gesturestart or gesturechange lies under the pen's surface. Make it passive, and stop the scroll with touch-action: none."
let warned = ref(false)
let warnsOfFreeze = () =>
  if !warned.contents {
    warned := true
    Console.warn(freezeWarning)
  }

/** `onEvent` hears each pointer event the browser sends, and `onPoint` each
 * point read from it, a coalesced one included, before the pad drops a
 * repeat. `tools` draws over the surface. The pen has no settings: the
 * host sets the theme on the page. `mode` says how the ink meets the page:
 * `#cover` hides what is under it, and with `#glaze` the page shows through,
 * so a color over black print keeps the print black. `effect` is the
 * shader effects over the ink, as the Pen page says: the pad keeps it. A
 * backdrop the host lays with `pad.lays` draws under the ink, and the ink
 * glazes it in the same canvas. */
@react.component
let make = leaf((
  ~pad: Pad.t,
  ~theme: option<string>=?,
  ~mode: [#cover | #glaze]=#cover,
  ~effect: option<array<Effect.pass>>=?,
  ~onEvent: (string, Browser.pointerEvent) => unit=(_, _) => (),
  ~onPoint: (string, Browser.pointerEvent, Gesture.pointer) => unit=(_, _, _) => (),
  ~tools: React.element=React.null,
  ~meter: option<Painter.meter>=?,
  ~painter: option<painting>=?,
) => {
  let surface = React.useRef(Nullable.null)
  React.useEffect1(() => {
    effect->Option.forEach(effect => pad.effect = effect)
    None
  }, [effect])
  React.useEffect1(() => {
    pad.glaze = mode == #glaze
    None
  }, [mode])
  // The theme: the host's, or read from the page's own background.
  React.useEffect1(() => {
    switch theme {
    | Some(theme) => {
        pad.theme = theme
        None
      }
    | None =>
      surface.current
      ->Nullable.toOption
      ->Option.map(element => {
        let reads = () => {
          let bg = Canvas.cssVar(element, "--bg")
          pad.theme = Canvas.lightness(bg)->Option.mapOr("light", light => light < 0.5 ? "dark" : "light")
        }
        reads()
        Canvas.themeChanges(reads)
      })
    }
  }, [theme])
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
  // The pad keeps the pane's size, so the delete cross stays inside it.
  React.useEffect0(() =>
    surface.current
    ->Nullable.toOption
    ->Option.map(element =>
      Canvas.resizes(element, () => {
        let box = element->Browser.rect
        pad.pane = {width: box.width, height: box.height}
      })
    )
  )
  // Native listeners: not passive, so the iPad does not scroll, zoom or
  // select; and the pen's coalesced events, for a smooth line.
  React.useEffect0(() =>
    surface.current
    ->Nullable.toOption
    ->Option.map(
      element => {
        // One read of the surface's place for each DOM event: the coalesced
        // events share it.
        let pointer = (~origin=element->Browser.rect, event: Browser.pointerEvent): Gesture.pointer => {
          pad.paneAt = {x: origin.left, y: origin.top}
          let tilted = Brush.asksForTilt(Pad.brushNow(pad))
          {
            id: event.pointerId,
            kind: event.pointerType == "touch" ? Touch : Pen,
            x: event.clientX -. origin.left,
            y: event.clientY -. origin.top,
            // A pointer with no pressure and no button hovers: the gestures
            // read a pen's pressure to know that it touches. A mouse gives
            // no pressure of its own: it presses as a hand does normally.
            pressure: event.pointerType == "mouse"
              ? event.buttons != 0 ? pad.settings.normal : 0.
              : event.pressure > 0. || event.buttons == 0
              ? event.pressure
              : pad.settings.normal,
            t: event.timeStamp,
            altitude: ?(tilted ? event.altitudeAngle : None),
            azimuth: ?(tilted ? event.azimuthAngle : None),
            mouse: event.pointerType == "mouse",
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
        // One animation loop runs while the view glides.
        let gliding = ref(false)
        // A pointer that went down on a control is the control's, until it lifts.
        let controls: Set.t<int> = Set.make()
        let down = (event: Browser.pointerEvent) =>
          if Browser.onControl(event) {
            controls->Set.add(event.pointerId)
            onEvent("control", event)
          } else {
            latest->Dict.set(event.pointerId->Int.toString, event.timeStamp)
            onEvent("down", event)
            event->Browser.preventDefault
            try element->Browser.capture(event.pointerId) catch {
            | _ => ()
            }
            let at = pointer(event)
            onPoint("down", event, at)
            // A hold on the page opens nothing: the tray holds the tools, so
            // no timer says that the pen was held.
            pad.takes(Down(at))
          }
        let move = (event: Browser.pointerEvent) =>
          if !(controls->Set.has(event.pointerId)) {
            onEvent("move", event)
            event->Browser.preventDefault
            let origin = element->Browser.rect
            Tilia.batch(() => event
            ->Browser.coalesced
            ->Array.forEach(
              one => {
                let at = pointer(~origin, one)
                // The recording keeps every event, repeats too: the replay drops
                // them the same way.
                onPoint("move", one, at)
                if newer(one) {
                  pad.takes(Move(at))
                }
              },
            ))
            if pad.touchesFrozen {
              warnsOfFreeze()
            }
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
            if pad.glide != None && !gliding.contents {
              gliding := true
              let rec glides = last =>
                Browser.frame(now => {
                  pad.glides(now -. last)
                  pad.glide == None ? gliding := false : glides(now)
                })
              glides(Browser.now())
            }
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
        <Layers pad glaze={mode == #glaze && pad.backdrop->Option.isNone} dark={pad.theme == "dark"} ?meter ?painter />
        <Selection pad />
        <Eraser pad />
      </Paper>
    </div>
    <TrayView pad />
    tools
  </main>
})
