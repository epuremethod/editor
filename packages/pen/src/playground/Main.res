// The playground's pad: a pad whose settings the playground keeps in the
// browser's storage, its view, and the tools to look at it: the event log
// and the recorder.

open TiliaReact

let key = "scribble.settings"

let pad = Pad.make(
  ~settings=?Browser.stored(key)->Option.flatMap(text =>
    try Some(JSON.parseOrThrow(text)) catch {
    | _ => None
    }
  ),
  ~onSettings=json => Browser.stores(key, JSON.stringify(json)),
)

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

switch ReactDOM.querySelector("#root") {
| Some(root) =>
  ReactDOM.Client.createRoot(root)->ReactDOM.Client.Root.render(
    <ScribbleView
      pad
      onEvent=Log.keeps
      onPoint=Recorder.keeps
      tools={<>
        <Events />
        <Record />
        <Shown />
      </>}
    />,
  )
| None => ()
}
