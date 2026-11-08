// The few calls of the 2D canvas the painter needs, typed.

type ctx
type path

@send external context: (Dom.element, string) => ctx = "getContext"
@set external setWidth: (Dom.element, int) => unit = "width"
@set external setHeight: (Dom.element, int) => unit = "height"
@get external getWidth: Dom.element => int = "width"
@get external getHeight: Dom.element => int = "height"

@new external path: string => path = "Path2D"

@send external setTransform: (ctx, float, float, float, float, float, float) => unit = "setTransform"
@send external clearRect: (ctx, float, float, float, float) => unit = "clearRect"
@send external save: ctx => unit = "save"
@send external restore: ctx => unit = "restore"
@send external beginPath: ctx => unit = "beginPath"
@send external rect: (ctx, float, float, float, float) => unit = "rect"
@send external clip: ctx => unit = "clip"
@send external strokePath: (ctx, path) => unit = "stroke"
@send external fillPath: (ctx, path) => unit = "fill"
@send external moveTo: (ctx, float, float) => unit = "moveTo"
@send external lineTo: (ctx, float, float) => unit = "lineTo"
@send external stroke: ctx => unit = "stroke"
@send external drawImage: (ctx, Dom.element, float, float) => unit = "drawImage"
@send
external drawPart: (ctx, Dom.element, float, float, float, float, float, float, float, float) => unit =
  "drawImage"

@set external strokeStyle: (ctx, string) => unit = "strokeStyle"
@set external fillStyle: (ctx, string) => unit = "fillStyle"
@set external lineWidth: (ctx, float) => unit = "lineWidth"
@set external lineCap: (ctx, string) => unit = "lineCap"
@set external lineJoin: (ctx, string) => unit = "lineJoin"
@set external globalAlpha: (ctx, float) => unit = "globalAlpha"
@set external composite: (ctx, string) => unit = "globalCompositeOperation"

@val external createElement: string => Dom.element = "document.createElement"

let devicePixelRatio: unit => float = %raw(`() => window.devicePixelRatio || 1`)

/** A CSS custom property, as the page resolves it on this element. */
let cssVar: (Dom.element, string) => string = %raw(`(element, name) => getComputedStyle(element).getPropertyValue(name).trim()`)

/** Sets a style property of an element. */
let setStyle: (Dom.element, string, string) => unit = %raw(`(element, name, value) => element.style.setProperty(name, value)`)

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
