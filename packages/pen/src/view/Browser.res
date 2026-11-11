// The few browser calls the view needs, typed.

type pointerEvent = {
  pointerId: int,
  pointerType: string,
  clientX: float,
  clientY: float,
  pressure: float,
  /** Milliseconds since the page loaded, when the event happened. */
  timeStamp: float,
  /** The pen's tilt in radians, where the browser gives it. */
  altitudeAngle?: float,
  azimuthAngle?: float,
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
  // A control over the surface (the delete sign, a note's word) keeps its
  // own touches, so its tap becomes a click.
  const block = event => {
    if (!(event.target && event.target.closest && event.target.closest("button, a, input, [data-control]"))) event.preventDefault()
  }
  const kinds = ["touchstart", "touchmove", "touchend", "gesturestart", "gesturechange", "dblclick"]
  for (const kind of kinds) element.addEventListener(kind, block, { passive: false })
  return () => { for (const kind of kinds) element.removeEventListener(kind, block) }
}`)

/** The pointer went down on a control over the surface: the surface lets it
 * be, and the control gets its click. The delete sign answers to a finger or
 * a mouse: a pen there writes. */
let onControl: pointerEvent => bool = %raw(`event => {
  const target = event.target
  if (!(target && target.closest && target.closest("button, a, input, [data-control]"))) return false
  return !(event.pointerType === "pen" && target.closest(".sign--delete"))
}`)

/** Milliseconds since the page loaded. */
let now: unit => float = %raw(`() => performance.now()`)
/** Calls back before the next repaint, with the time in ms. */
@val external frame: (float => unit) => unit = "requestAnimationFrame"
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
let stored: string => option<string> = %raw(`key => { try { return localStorage.getItem(key) ?? undefined } catch { return undefined } }`)
let stores: (string, string) => unit = %raw(`(key, value) => { try { localStorage.setItem(key, value) } catch {} }`)

let setTheme: string => unit = %raw(`name => { document.documentElement.dataset.theme = name }`)

/** Opens the browser's color picker of an `<input type="color">`. Safari
 * opens it only from a touch's lift or a click. */
let opensPicker: Dom.element => unit = %raw(`element => {
  try { if (element.showPicker) element.showPicker(); else element.click() } catch { element.click() }
}`)
