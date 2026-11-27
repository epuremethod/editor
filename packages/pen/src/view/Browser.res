// The few browser calls the view needs, typed.

type pointerEvent = {
  pointerId: int,
  pointerType: string,
  clientX: float,
  clientY: float,
  pressure: float,
  /** The buttons that are down: not 0 while a mouse or a pen touches. */
  buttons: int,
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
  // No touchmove and no gesture here: a listener that Safari must wait for
  // at each move freezes every touch of the page after a rest of the pencil.
  const kinds = ["touchstart", "touchend", "dblclick"]
  for (const kind of kinds) element.addEventListener(kind, block, { passive: false })
  return () => { for (const kind of kinds) element.removeEventListener(kind, block) }
}`)

/** The pointer went down on a control over the surface: the surface lets it
 * be, and the control gets its click, from a pen too. */
let onControl: pointerEvent => bool = %raw(`event => {
  const target = event.target
  return Boolean(target && target.closest && target.closest("button, a, input, [data-control]"))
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

/** The cell of the tray that the pointer went down on: the `data-testid` of
 * the nearest element that has one. ReScript's JSX types no other data
 * attribute. */
let cellOf: pointerEvent => option<string> = %raw(`event => {
  const target = event.target
  const cell = target && target.closest ? target.closest("[data-testid]") : null
  return cell ? cell.dataset.testid : undefined
}`)

/** Puts the bytes of an RGBA picture of this size into a canvas, one byte
 * for each channel of each pixel. */
let putsPixels: (Dom.element, Uint8ClampedArray.t, int, int) => unit = %raw(`(canvas, rgba, width, height) => {
  const context = canvas.getContext("2d")
  if (context) context.putImageData(new ImageData(rgba, width, height), 0, 0)
}`)

type windowSize = {width: float, height: float}

let windowSize: unit => windowSize = %raw(`() => ({width: window.innerWidth, height: window.innerHeight})`)

/** Calls back when the window's size changes. Answers a stop. */
let windowResizes: (unit => unit) => (unit => unit) = %raw(`callback => {
  window.addEventListener("resize", callback)
  return () => window.removeEventListener("resize", callback)
}`)

/** Calls back when the page shows again. Answers a stop. */
let pageShows: (unit => unit) => (unit => unit) = %raw(`callback => {
  const visible = () => {
    if (document.visibilityState === "visible") callback()
  }
  document.addEventListener("visibilitychange", visible)
  window.addEventListener("pageshow", callback)
  return () => {
    document.removeEventListener("visibilitychange", visible)
    window.removeEventListener("pageshow", callback)
  }
}`)

/** The element's parent. */
@get external parent: Dom.element => Dom.element = "parentElement"
