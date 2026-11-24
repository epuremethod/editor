// The pressure trial: a huge pen, and a slider for the normal pressure.
// Anna draws lines with and without the pressure side by side, and moves the
// normal until they are as wide. The page keeps only the slider's value.

open TiliaReact

let key = "pen.pressure-trial.normal"
let lowest = 0.02
let highest = 0.2

let stored =
  Browser.stored(key)
  ->Option.flatMap(Float.fromString)
  ->Option.filter(normal => normal >= lowest && normal <= highest)

let pad = Pad.make()
pad.sets({
  ...pad.settings,
  width: 20.,
  pressure: true,
  normal: stored->Option.getOr(Ink.defaults.normal),
})

let setsNormal = normal => {
  pad.sets({...pad.settings, normal})
  Browser.stores(key, normal->Float.toString)
}

let setsPressure = pressure => pad.sets({...pad.settings, pressure})

module Bar = {
  @react.component
  let make = leaf(() => {
    let settings = pad.settings
    let choice = (on, label) =>
      <button
        className={settings.pressure == on ? "word on" : "word"} onClick={_ => setsPressure(on)}
      >
        {React.string(label)}
      </button>
    <div className="trial">
      <input
        className="trial__slider"
        type_="range"
        min={lowest->Float.toString}
        max={highest->Float.toString}
        step=0.001
        value={settings.normal->Float.toString}
        onChange={event =>
          (event->ReactEvent.Form.target)["value"]->Float.fromString->Option.forEach(setsNormal)}
      />
      <b className="trial__normal"> {React.string(settings.normal->Float.toFixed(~digits=3))} </b>
      <span className="trial__words">
        <span> {React.string("Pressure")} </span>
        {choice(true, "on")}
        {choice(false, "off")}
      </span>
      <button className="word" onClick={_ => pad.clears()}> {React.string("Clear")} </button>
    </div>
  })
}

module Page = {
  @react.component
  let make = () => <ScribbleView pad theme="light" tools={<Bar />} />
}

switch ReactDOM.querySelector("#root") {
| Some(root) => ReactDOM.Client.createRoot(root)->ReactDOM.Client.Root.render(<Page />)
| None => ()
}
