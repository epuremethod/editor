// How a stroke looks: its color, its opacity and its half width, from the
// theme, the page's tokens and the settings. A stroke with no ink takes the
// theme's text color, or the page's main token when it gives one.

let textOf = (~theme: string, ~tokens: Ink.tokens) => {
  let (light, dark) = Ink.text
  Ink.opaque(tokens.main == "" ? theme == "dark" ? dark : light : tokens.main)
}

/** "#rrggbb", with the ink's alpha laid over the whole stroke. */
let colorOf = (stroke: Pad.stroke, ~theme, ~tokens) =>
  switch stroke.ink {
  | None => textOf(~theme, ~tokens)
  | Some(ink) => Ink.opaque(Ink.shown(ink, ~theme, ~tokens))
  }

/** The brush's opacity, times the ink's alpha. An unknown brush draws as
 * pen@1. */
let opacityOf = (stroke: Pad.stroke, ~theme) =>
  Brush.drawing(Pad.brushOf(stroke)).opacity *.
  stroke.ink->Option.mapOr(1., ink => Ink.alphaOf(ink, ~theme))

/** A stroke's look in the ribbon, at this depth. */
let make = (stroke: Pad.stroke, ~theme, ~tokens, ~settings, ~depth): Ribbon.look => {
  half: Pad.widthOf(stroke, settings) /. 2.,
  depth,
  color: Ribbon.colorOf(colorOf(stroke, ~theme, ~tokens), opacityOf(stroke, ~theme)),
}
