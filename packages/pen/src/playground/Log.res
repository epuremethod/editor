// What the browser sends, kept for a look on the pad: the last pointer
// events, with their pointer id, kind and time. A run of moves of one
// pointer is one line with a count.

type line = {
  at: float,
  name: string,
  id: int,
  kind: string,
  x: float,
  y: float,
  pressure: float,
  mutable count: int,
}

let (lines, sets) = Tilia.signal(([]: array<line>))

let (shown, shows) = Tilia.signal(false)

let most = 40

let keeps = (name, event: Browser.pointerEvent) =>
  if shown.value {
    let previous = lines.value->Array.at(-1)
    switch previous {
    | Some(last) if name == "move" && last.name == "move" && last.id == event.pointerId => {
        let line = {...last, count: last.count + 1, x: event.clientX, y: event.clientY, pressure: event.pressure}
        sets([...lines.value->Array.slice(~start=0, ~end=-1), line])
      }
    | _ => {
        let line = {
          at: Browser.now(),
          name,
          id: event.pointerId,
          kind: event.pointerType,
          x: event.clientX,
          y: event.clientY,
          pressure: event.pressure,
          count: 1,
        }
        let all = [...lines.value, line]
        sets(all->Array.length > most ? all->Array.slice(~start=all->Array.length - most) : all)
      }
    }
  }

let clears = () => sets([])
