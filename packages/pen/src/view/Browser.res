// The few browser calls the view needs, typed.

type pointerEvent = {
  pointerId: int,
  pointerType: string,
  clientX: float,
  clientY: float,
  pressure: float,
  /** Milliseconds since the page loaded, when the event happened. */
  timeStamp: float,
}

type rect = {left: float, top: float, width: float, height: float}

@send external rect: Dom.element => rect = "getBoundingClientRect"

@send
external listen: (Dom.element, string, pointerEvent => unit, {"passive": bool}) => unit =
  "addEventListener"
@send
external unlisten: (Dom.element, string, pointerEvent => unit) => unit = "removeEventListener"

@send external preventDefault: pointerEvent => unit = "preventDefault"

/** Safari starts its own gestures (double tap, loupe, scroll) from touch
 * events: preventDefault on pointer events does not stop them. These
 * listeners, not passive, stop them on the element. Answers a function
 * that removes them. */
let blocksGestures: Dom.element => (unit => unit) = %raw(`element => {
  const block = event => event.preventDefault()
  const kinds = ["touchstart", "touchmove", "touchend", "gesturestart", "gesturechange", "dblclick"]
  for (const kind of kinds) element.addEventListener(kind, block, { passive: false })
  return () => { for (const kind of kinds) element.removeEventListener(kind, block) }
}`)

/** Milliseconds since the page loaded. */
let now: unit => float = %raw(`() => performance.now()`)
@send external capture: (Dom.element, int) => unit = "setPointerCapture"

/** The events the browser merged into this one, for a smooth line: Safari
 * on the iPad gives them; elsewhere, the event alone. */
let coalesced: pointerEvent => array<pointerEvent> = %raw(`
  event => {
    const merged = event.getCoalescedEvents ? event.getCoalescedEvents() : []
    return merged.length > 0 ? merged : [event]
  }
`)

/** The browser's storage, or nothing in a private window. */
let storage: Pad.storage = {
  read: %raw(`key => { try { return localStorage.getItem(key) ?? undefined } catch { return undefined } }`),
  write: %raw(`(key, value) => { try { localStorage.setItem(key, value) } catch {} }`),
}

let setTheme: string => unit = %raw(`name => { document.documentElement.dataset.theme = name }`)
