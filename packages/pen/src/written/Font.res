// A font of Written: a file that written/glyphs.mjs makes once from a
// font's sources. The host gives the font, and its kind decides how a text
// is drawn. A sign stands on the base at y = 0, and y goes up.

type kind =
  /** Each sign is drawn with lines, as pen strokes. */
  | @as("line") Line
  /** Each sign is filled, as a paint area. */
  | @as("fill") Fill

/** A sign: its advance, and its lines (x, y, x, y…) in a line font or its
 * outline, an SVG path, in a fill font. */
type glyph = {w: float, l?: array<array<float>>, d?: string}

type t = {
  kind: kind,
  name: string,
  /** The height of a capital, in the font's units. */
  capital: float,
  /** The empty margin before each sign, that Written takes off. */
  margin?: float,
  signs: Dict.t<glyph>,
  /** The pairs of signs that the font moves closer or apart. */
  kerning?: Dict.t<float>,
}

/** A font file that the host read, as JSON. */
external ofJson: JSON.t => t = "%identity"
