// The recorder, a temporary tool: + starts a recording on a blank page, ■
// stops it and sends it to the dev server, which keeps it in
// packages/pen/cases. It records the raw pointer events, with their time.

type recording = {
  start: float,
  screen: Case.screen,
  view: Gesture.view,
  events: array<Case.event>,
}

let (current, sets) = Tilia.signal((None: option<recording>))

/** The name of the last case kept, or why it was not. */
let (said, says) = Tilia.signal("")

let post: string => promise<string> = %raw(`async body => {
  const response = await fetch("/__cases", { method: "POST", body })
  if (!response.ok) throw new Error("the server answered " + response.status)
  return (await response.json()).name
}`)

external json: 'a => JSON.t = "%identity"

let starts = (pad: Pad.t, ~screen: Case.screen) => {
  pad.clears()
  says("")
  sets(Some({start: Browser.now(), screen, view: pad.view, events: []}))
}

/** Keeps one event, if a recording runs. */
let keeps = (kind: string, event: Browser.pointerEvent, pointer: Gesture.pointer) =>
  current.value->Option.forEach(recording =>
    recording.events->Array.push({
      kind,
      id: event.pointerId,
      pointer: event.pointerType,
      x: pointer.x,
      y: pointer.y,
      p: event.pressure,
      t: Math.max(0., event.timeStamp -. recording.start),
    })
  )

let stops = async () =>
  switch current.value {
  | None => ()
  | Some(recording) => {
      sets(None)
      try {
        let name = await post(
          JSON.stringify(
            json({"screen": recording.screen, "view": recording.view, "events": recording.events}),
          ),
        )
        says(`${name} · ${recording.events->Array.length->Int.toString} events`)
      } catch {
      | JsExn(error) => says(error->JsExn.message->Option.getOr("not kept"))
      }
    }
  }
