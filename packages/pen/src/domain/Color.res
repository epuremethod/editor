// OKLCH colors, fitted to sRGB, and their "#rrggbbaa" form.

type t = {l: float, c: float, h: float}

let pi = Math.Constants.pi

/** The color in linear sRGB. A channel outside 0..1 does not fit the gamut. */
let linear = (l, c, h) => {
  let a = c *. Math.cos(h *. pi /. 180.)
  let b = c *. Math.sin(h *. pi /. 180.)
  let big = Math.pow(l +. 0.3963377774 *. a +. 0.2158037573 *. b, ~exp=3.)
  let mid = Math.pow(l -. 0.1055613458 *. a -. 0.0638541728 *. b, ~exp=3.)
  let small = Math.pow(l -. 0.0894841775 *. a -. 1.291485548 *. b, ~exp=3.)
  [
    4.0767416621 *. big -. 3.3077115913 *. mid +. 0.2309699292 *. small,
    -1.2684380046 *. big +. 2.6097574011 *. mid -. 0.3413193965 *. small,
    -0.0041960863 *. big -. 0.7034186147 *. mid +. 1.707614701 *. small,
  ]
}

let fits = rgb => rgb->Array.every(value => value >= -0.0001 && value <= 1.0001)

/** The strength, reduced until the color fits sRGB. */
let fit = (l, c, h) =>
  if fits(linear(l, c, h)) {
    c
  } else {
    let low = ref(0.)
    let high = ref(c)
    for _ in 0 to 13 {
      let middle = (low.contents +. high.contents) /. 2.
      if fits(linear(l, middle, h)) {
        low := middle
      } else {
        high := middle
      }
    }
    low.contents
  }

let inRange = (color: t) => fits(linear(color.l, color.c, color.h))

let shown = (color: t) => {l: color.l, c: fit(color.l, color.c, color.h), h: color.h}

let css = (color: t) => {
  let s = shown(color)
  `oklch(${s.l->Float.toFixed(~digits=4)} ${s.c->Float.toFixed(~digits=4)} ${s.h->Float.toFixed(~digits=2)})`
}

let toScreen = value => value <= 0.0031308 ? 12.92 *. value : 1.055 *. Math.pow(value, ~exp=1. /. 2.4) -. 0.055

let toByte = value => {
  let digits = Math.round(toScreen(Math.max(0., Math.min(1., value))) *. 255.)->Float.toInt->Int.toString(~radix=16)
  digits->String.length == 1 ? "0" ++ digits : digits
}

/** The color in sRGB as "#rrggbbaa". */
let hex = (color: t) => {
  let s = shown(color)
  let channels = linear(s.l, s.c, s.h)->Array.map(toByte)->Array.join("")
  `#${channels}ff`
}

let channel = (text, start) =>
  Int.fromString(text->String.slice(~start, ~end=start + 2), ~radix=16)->Option.getOr(0)

let toLinear = byte => {
  let value = Int.toFloat(byte) /. 255.
  value <= 0.04045 ? value /. 12.92 : Math.pow((value +. 0.055) /. 1.055, ~exp=2.4)
}

/** A color from its three sRGB bytes. */
let ofBytes = (red, green, blue) => {
  let r = toLinear(red)
  let g = toLinear(green)
  let b = toLinear(blue)
  let big = Math.cbrt(0.4122214708 *. r +. 0.5363325363 *. g +. 0.0514459929 *. b)
  let mid = Math.cbrt(0.2119034982 *. r +. 0.6806995451 *. g +. 0.1073969566 *. b)
  let small = Math.cbrt(0.0883024619 *. r +. 0.2817188376 *. g +. 0.6299787005 *. b)
  let l = 0.2104542553 *. big +. 0.793617785 *. mid -. 0.0040720468 *. small
  let a = 1.9779984951 *. big -. 2.428592205 *. mid +. 0.4505937099 *. small
  let bb = 0.0259040371 *. big +. 0.7827717662 *. mid -. 0.808675766 *. small
  let h = Math.atan2(~y=bb, ~x=a) *. 180. /. pi
  {l, c: Math.hypot(a, bb), h: h < 0. ? h +. 360. : h}
}

/** A color from "#rrggbb" or "#rrggbbaa". */
let ofHex = (text: string) => ofBytes(channel(text, 1), channel(text, 3), channel(text, 5))
