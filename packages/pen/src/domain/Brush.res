// A brush turns pen points into curves, and lays the ink along them. It stores
// no data of its own: the file keeps only curves and straight pieces, and the
// id, version and settings of its brush.

type t = {
  /** The id and version, such as "pen@1". */
  id: string,
  /** The opacity of the whole stroke, from 0 to 1. */
  opacity: float,
  /** The brush reads the pen's altitude and azimuth. */
  tilt?: bool,
}

let pen = {id: "pen@1", opacity: 1.}

let watercolor = {id: "watercolor@1", opacity: 0.45}

let known = [pen, watercolor]

/** The brush that draws a stroke kept with `brush`: a stroke of an unknown
 * brush is drawn with pen@1, so it stays visible. */
let drawing = (brush: t) =>
  known->Array.some(one => one.id == brush.id) ? brush : pen

/** The pen's tilt is captured only for a brush that asks for it. */
let asksForTilt = (brush: t) =>
  known->Array.find(one => one.id == brush.id)->Option.flatMap(one => one.tilt)->Option.getOr(false)

/** Freezes the curves the raw points now allow. Only the brushes that give
 * curves exist so far: pen@1 and watercolor@1 both fit. */
let freezes = (_brush: t, freezer: Ink.freezer, raw, settings, ~lifted) =>
  Ink.freezes(freezer, raw, settings, ~lifted)

/** The whole stroke, fitted once: a single point is a dot. */
let line = (brush: t, raw: array<Ink.point>, settings): Ink.line =>
  switch raw {
  | [] => Bezier([])
  | [one] => Single(one)
  | _ => {
      let freezer = Ink.freezer()
      freezes(brush, freezer, raw, settings, ~lifted=true)
      Bezier(freezer.curves)
    }
  }
