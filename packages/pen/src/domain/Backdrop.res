// What the host lays under the ink, on the pen's own canvas: a paper color
// and images placed on the pad, such as the tiles of a PDF. The pen draws
// them in the same frame as the ink, so they follow the finger as the ink
// does.

/** An image the GPU can read: an ImageBitmap, a canvas or a loaded image. */
type image

/** The host's image as one the GPU reads: the host gives only an
 * ImageBitmap, a canvas or a loaded image. */
external image: 'a => image = "%identity"

/** An image and the rectangle it covers, in pad units. The key names the
 * image: the pen sends it to the GPU once for each key. */
type tile = {key: string, image: image, x: float, y: float, width: float, height: float}

/** `paper` is a CSS color that fills the canvas: with a backdrop, the
 * canvas is opaque. The tiles are drawn in order, the later ones on top.
 * The GPU keeps the images of the tiles and of the keys in `kept`, and
 * lets the others go. */
type t = {paper: string, tiles: array<tile>, kept: array<string>}

/** The keys whose images the GPU keeps. */
let keeps = (backdrop: t) => {
  let keys = Set.fromArray(backdrop.kept)
  backdrop.tiles->Array.forEach(tile => keys->Set.add(tile.key))
  keys
}
