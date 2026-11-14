// The few calls of the canvas and the page the painter needs, typed.

@set external setWidth: (Dom.element, int) => unit = "width"
@set external setHeight: (Dom.element, int) => unit = "height"
@get external getWidth: Dom.element => int = "width"
@get external getHeight: Dom.element => int = "height"

let devicePixelRatio: unit => float = %raw(`() => window.devicePixelRatio || 1`)

/** A CSS custom property, as the page resolves it on this element. */
let cssVar: (Dom.element, string) => string = %raw(`(element, name) => getComputedStyle(element).getPropertyValue(name).trim()`)

let setClass: (Dom.element, string, bool) => unit = %raw(`(element, name, on) => element.classList.toggle(name, on)`)

/** The lightness of a CSS color, by drawing one pixel. */
let lightness: string => option<float> = %raw(`color => {
  if (!color) return undefined
  try {
    const canvas = document.createElement("canvas")
    canvas.width = 1; canvas.height = 1
    const g = canvas.getContext("2d")
    g.fillStyle = "#000"
    g.fillStyle = color
    g.fillRect(0, 0, 1, 1)
    const [r, gr, b] = g.getImageData(0, 0, 1, 1).data
    return (0.2126 * r + 0.7152 * gr + 0.0722 * b) / 255
  } catch { return undefined }
}`)

/** Calls back when the element's size changes, and now. Answers a stop. */
let resizes: (Dom.element, unit => unit) => (unit => unit) = %raw(`(element, callback) => {
  const observer = new ResizeObserver(() => callback())
  observer.observe(element)
  return () => observer.disconnect()
}`)

/** Calls back when the page's theme attribute changes. Answers a stop. */
let themeChanges: (unit => unit) => (unit => unit) = %raw(`callback => {
  const observer = new MutationObserver(() => callback())
  observer.observe(document.documentElement, {attributes: true, attributeFilter: ["data-theme", "class"]})
  return () => observer.disconnect()
}`)
