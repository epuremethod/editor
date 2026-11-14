// The playground's pad: a pad whose settings and drawing the playground keeps
// in the browser's storage, its view, and the tools to look at it: the event
// log, the recorder and the size of the saved file.

open TiliaReact

let key = "scribble.pen-settings"

let drawingKey = "scribble.drawing"
let themeKey = "scribble.theme"

/** The theme the Theme switch last chose: maia's light and dark themes. */
let (theme, setsTheme) = Tilia.signal(Browser.stored(themeKey)->Option.getOr("light"))

let pad = Pad.make(
  ~settings=?Browser.stored(key)->Option.flatMap(text =>
    try Some(JSON.parseOrThrow(text)) catch {
    | _ => None
    }
  ),
  ~onSettings=json => Browser.stores(key, JSON.stringify(json)),
  ~onTheme=next => {
    Browser.stores(themeKey, next)
    setsTheme(next)
  },
)

// `?effect=check` or `?effect=write` tries a shader effect.
switch %raw(`new URLSearchParams(location.search).get("effect")`) {
| Nullable.Value("check") => pad.effect = Effects.check(~start=%raw(`performance.now() / 1000`))
| Nullable.Value("write") => pad.effect = Effects.write
| _ => ()
}

// `?backdrop` lays a printed page under the ink, and the ink glazes it.
let printed: bool = %raw(`new URLSearchParams(location.search).has("backdrop")`)
if printed {
  pad.lays(Some(Printed.backdrop()))
}

let (saved, says) = Tilia.signal("")

/** Keeps the drawing in the browser's storage, as the file. */
let saves = async () => {
  let bytes = await File.encode(pad.strokes, pad.settings)
  Browser.stores(drawingKey, File.toBase64(bytes))
  let kib = Int.toFloat(bytes->File.byteCount) /. 1024.
  says(`${pad.strokes->Array.length->Int.toString} strokes · ${kib->Float.toFixed(~digits=1)} KiB`)
}

switch Browser.stored(drawingKey) {
| Some(text) if text != "" =>
  try pad.loads(File.decode(File.ofBase64(text))) catch {
  | _ => ()
  }
| _ => ()
}

/** A drawing saves itself 2 s after the last change of its strokes, and never
 * while a pen or a finger is down. */
let () = {
  let timer = ref(None)
  let changed = ref(false)
  let known = ref(pad.strokes)
  let cancel: unit => unit = Tilia.watch(() => (pad.strokes, pad.gesture), ((strokes, gesture)) => {
    if strokes !== known.contents {
      known := strokes
      changed := true
    }
    timer.contents->Option.forEach(clearTimeout)
    timer := None
    switch gesture {
    | Idle if changed.contents =>
      timer := Some(setTimeout(() => {
        timer := None
        changed := false
        saves()->ignore
      }, 2000))
    | _ => ()
    }
  })
  ignore(cancel)
}

/** `?debug` in the address shows the diagnostic line and the events log. */
let debug: bool = %raw(`new URLSearchParams(location.search).has("debug")`)

/** The pointers that are down now, as "pen#3", and a note on the last pen
 * contact that had no up. */
let (downs, setsDowns) = Tilia.signal(([]: array<string>))
let (note, setsNote) = Tilia.signal("")

let hears = (name, event: Browser.pointerEvent) => {
  Log.keeps(name, event)
  if debug {
    let label = `${event.pointerType}#${event.pointerId->Int.toString}`
    switch name {
    | "down" => {
        setsNote(
          event.pointerType != "touch" &&
            switch pad.gesture {
            | Writing(_) => true
            | _ => false
            }
            ? "the contact before had no up"
            : "",
        )
        setsDowns([...downs.value->Array.filter(one => one != label), label])
      }
    | "up" | "cancel" => setsDowns(downs.value->Array.filter(one => one != label))
    | "control" if event.pointerType != "touch" => pad.outcome = "refused: on a control"
    | _ => ()
    }
  }
}

let number = Ink.number

/** The last events the browser sent: a time, a name, the pointer. */
module Events = {
  @react.component
  let make = leaf(() =>
    Log.shown.value
      ? <pre className="log">
          {Log.lines.value
          ->Array.map(line =>
            `${(line.at /. 1000.)->Float.toFixed(~digits=3)} ${line.name}${line.count > 1
                ? ` ×${line.count->Int.toString}`
                : ""} ${line.kind} #${line.id->Int.toString} ${number(line.x)},${number(line.y)} p${line.pressure->Float.toFixed(~digits=2)}`
          )
          ->Array.join("\n")
          ->React.string}
        </pre>
      : React.null
  )
}

let showsPicture: string => unit = %raw(`png => {
  const page = window.open()
  if (page) page.document.body.innerHTML = '<img style="max-width:100%" src="data:image/png;base64,' + png + '">'
}`)

/** A picture of the part of the pad in view, at 2 pixels for each unit. */
let snapshots = () => {
  let view = pad.view
  pad.snapshot(
    ~x=view.x,
    ~y=view.y,
    ~width=pad.pane.width /. view.zoom,
    ~height=pad.pane.height /. view.zoom,
    ~scale=2.,
  )
}

/** The size of the saved file, a blank page and a picture of the view. */
module Drawing = {
  @react.component
  let make = leaf(() =>
    <div className="setting drawing">
      <span> {React.string(saved.value)} </span>
      <button className="word" onClick={_ => {
        pad.clears()
        saves()->ignore
      }}> {React.string("blank")} </button>
      <button className="word" onClick={_ =>
        snapshots()->Promise.thenResolve(picture => picture->Option.forEach(showsPicture))->ignore
      }> {React.string("snapshot")} </button>
    </div>
  )
}

/** Shows, hides or clears the event log, at the bottom left. */
module Shown = {
  @react.component
  let make = leaf(() => {
    let choice = (current, value, label) =>
      <button className={current ? "word on" : "word"} onClick={_ => Log.shows(value)}>
        {React.string(label)}
      </button>
    <div className="setting events-toggle">
      <span> {React.string("events")} </span>
      <span className="words">
        {choice(Log.shown.value, true, "show")}
        {choice(!Log.shown.value, false, "hide")}
        <button className="word" onClick={_ => Log.clears()}> {React.string("clear")} </button>
      </span>
    </div>
  })
}

@val @scope("document")
external surface: string => Nullable.t<Dom.element> = "querySelector"

/** The recorder's sign, at the top left: + starts, ■ stops and keeps. */
module Record = {
  @react.component
  let make = leaf(() => {
    let recording = Recorder.current.value->Option.isSome
    <div className="recorder">
      <button
        className={recording ? "sign sign--record on" : "sign sign--record"}
        onClick={_ =>
          if recording {
            Recorder.stops()->ignore
          } else {
            let screen =
              surface(".scribble__surface")
              ->Nullable.toOption
              ->Option.mapOr(({width: 0., height: 0.}: Case.screen), element => {
                let box = element->Browser.rect
                {width: box.width, height: box.height}
              })
            Recorder.starts(pad, ~screen)
          }}>
        <Icon svg={recording ? Icon.stop : Icon.record} />
      </button>
      <span className="recorder__said"> {React.string(recording ? "" : Recorder.said.value)} </span>
    </div>
  })
}

/** The state of the pad, in one line at the corner. */
module Debug = {
  let phase = (gesture: Gesture.state) =>
    switch gesture {
    | Idle => "idle"
    | Writing({pen, still}) => `writing #${pen->Int.toString}${still ? " still" : ""}`
    | Pressing({finger, moved}) => `finger #${finger->Int.toString}${moved ? " dragging" : ""}`
    | Pinching(_) => "pinch"
    | Lingering({finger}) => `lingering #${finger->Int.toString}`
    | Holding({holder}) => `rings #${holder->Int.toString}`
    }

  @react.component
  let make = leaf(() =>
    <div className="debug">
      {React.string(
        `${phase(pad.gesture)} | down: ${downs.value->Array.join(" ")} | live: ${pad.live != None ? "yes" : "no"} | selection: ${pad.selection->Array.length->Int.toString} | strokes: ${pad.strokes->Array.length->Int.toString} | tool: ${pad.settings.tool} | last pen: ${pad.outcome}${note.value == "" ? "" : ` (${note.value})`}`,
      )}
    </div>
  )
}

/** The recorder posts to the dev server, so the website has no use for it. */
let dev: bool = %raw(`import.meta.env.DEV`)

/** The page: the app sets maia's theme on the document, and the pen reads it. */
module Page = {
  @react.component
  let make = leaf(() => {
    let current = theme.value
    React.useEffect1(() => {
      Browser.setTheme(current == "dark" ? "midnight" : "paper")
      None
    }, [current])
    <ScribbleView
      pad
      theme=current
      mode={printed ? #glaze : #cover}
      onEvent=hears
      onPoint=Recorder.keeps
      tools={<>
        {dev || debug ? <Events /> : React.null}
        {dev ? <Record /> : React.null}
        <Drawing />
        {dev || debug ? <Shown /> : React.null}
        {debug ? <Debug /> : React.null}
      </>}
    />
  })
}

if debug {
  Log.shows(true)
}

switch ReactDOM.querySelector("#root") {
| Some(root) => ReactDOM.Client.createRoot(root)->ReactDOM.Client.Root.render(<Page />)
| None => ()
}
