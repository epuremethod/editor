# Session

Step 1 of the session fills **Intention**, step 3 fills **Technical**. When
the session closes, any choice worth remembering is appended to
`DECISIONS.md` and this file is cleared back to exactly what you are
reading. See `CONTRIBUTING.md`.

## Intention (2026-11-27): a render shape for what tilia draws, with Mark and Footnote

Anna asked to start the literate-testing plan with Mark and Footnote. Today
both are Gherkin `.feature` files. They are not on the docs, and a reviewer
reads them as stories.

**What changes, and for whom.** The reviewer of the editor reads each rule
as a card on the Operations page: the page as written, then what the person
sees. The same YAML runs in tilia's tests.

- A new fixture shape, **render**, in `packages/tilia/src/design/render/`.
  Each scenario holds:
  - `marks`: the host's code prefixes and their names, such as `{"!": mark}`.
  - `page`: the markdown text. `|` is the caret, as in the notation.
  - `when`: the acts, in the notation of the operations. It is optional.
  - `draws`: the HTML of the elements the page draws, in their order.
  - `shows`: the text the person sees, one line per block, after the acts.
    It holds no caret.
  - A page with no caret is drawn for a person who may only read. A page
    with a caret is drawn for a person who edits it.
  - `writes`: the markdown the host receives after the acts.
- `Mark.yaml` holds the `!` rule from minidoc. A mark starts only after the
  prefix and a space, or after the prefix, a word and a space. `!`,
  `!Hausdorff`, `!=`, `![](cover.png)` and `![an open cover](cover.png)`
  draw as code.
- `Footnote.yaml` holds the nine scenarios of `Footnote.feature`.
- The docs draw a render card. On the left is the page as written. On the
  right is the drawing, with the site's styles, and its HTML under it.
  Footnote cards go under the Footnote section, and a new section "Marked
  code" holds the Mark cards.
- `Mark.feature`, `Footnote.feature` and their steps go away.

**The fixture:** `packages/tilia/src/design/render/Mark.yaml` (15
scenarios) and `Footnote.yaml` (9 scenarios). Agreed on 2026-11-29.

### Technical (2026-11-29): the render shape, minimal

Only what `Mark.yaml` and `Footnote.yaml` need. A later fixture that needs
more adds it then.

**The runner**
- tilia's `vitest.config.mjs` also includes `src/design/render/*.yaml`.
- `render/steps.res` binds "a drawn page". Its `example` holds `marks`,
  `page`, `when`, `draws`, `shows` and `writes`. Only `page` is required.
- The step draws the field with `MarkdownSteps.field`, with no pause.
  `marks` becomes one host block, `{marks: [{prefix, name}]}`.
- A page with a caret is editable. A page with no caret is read-only.

**The caret**
- The step finds the caret in the model. A folded reference draws `1`, so
  a DOM offset cannot reach `[^co|ver]`.
- The step puts U+E000 in place of `|` and reads the page with the
  model's reader. The block and the index of U+E000 give the caret. The
  field then loads the page without it, and the step applies
  `focus(block, offset)`.

**The acts**
- Only the two acts the fixtures use: `down`, a `keydown` on the field,
  and `input(...)`, typed as `MarkdownSteps.typeAfter` types.
- Any other act fails with its name.

**The checks**
- `draws`: each line, `serialized`, equals the `outerHTML` of an element
  in the field, in the order of the list.
- `shows`: the plain text of each block, one line for each block.
- `writes`: the last markdown the host received. The trailing new lines
  are not compared.

**The docs**
- A transform `render` in `docs/src/render.mjs` draws one card for each
  scenario: the page as written on the left, the fixture's `draws`,
  `shows` or `writes` on the right.
- The `draws` HTML draws with tilia's styles for `.code--mark` and
  `.footnote`, and as code under it.
- `{{footnoteRender}}` goes under Footnote. A new section, "Marked code",
  holds `{{markRender}}`.

**What goes away**
- `Mark.feature`, `MarkSteps.res`, `Footnote.feature`, `FootnoteSteps.res`.

**Rejected**
- A server render of the card with `react-dom/server`: the field needs a
  DOM, a focus and tilia. The test asserts the fixture's lines.
- One `draws` for the whole field: a change of a wrapper would break every
  scenario.

### Triage (2026-11-29): which `.feature` files move to YAML

A scenario fits the render shape when it holds a markdown page, at most a
key or a typed line, and what the person sees or the host receives. Mouse
drags, timers, host calls and rule objects do not fit.

**Move whole**
- `Mark.feature` (10) and `Footnote.feature` (9): this session.

**Split: the drawing moves, the rest stays Gherkin**
- `Block.feature` (22): the 4 "draws as p, li, h3" and "draws its marks"
  scenarios need a `tag` key. The host's events, focus and new markdown
  stay.
- `Rule.feature` (6): "draws as a line" and "a reader sees the line" move.
  Backspace and a typed letter on a selected rule repeat
  `operations/rule.yaml` and go away. The click stays.
- `Callout.feature` (9): "draws a ×", "another kind draws no ×" and "a
  reader sees no ×" need a `removes` key. The clicks stay.
- `Markdown.feature` (27): "three blank lines show as two empty
  paragraphs" and "a block left alone keeps its bytes" move. The pause,
  the new texts and the merges stay.
- `Code.feature` (16): the draws need a `highlight` key that names a test
  host. Later, when a third key is worth it.

**Stay Gherkin**
- tilia: `Atoms` (76), `Conflict` (23), `Frontmatter` (59), `Grip` (33),
  `Sync` (25), `Cells` (8), `Links` (5), `Section` (7), `Blocks` (3). They
  test mouse acts, timers, host calls or rule objects.
- tilia `Merge` (17) is a model rule, not a drawing. It may move to the
  editor's storage YAML in its own session.
- editor `storage/Typed.feature` (30), `radif` (3 files) and `pen` (6
  files) draw no markdown page.

## Intention (2026-11-28): the line of a width shows above the pen

Anna found the line of wider, thinner, more and less hidden by the pen. It
showed centered on the place where the pen entered, and the pen goes down
from there. She asked for the line above the pen. A direct ask.

- `Tray.line` keeps the pen's place, `pen`. `at` stays the start of the
  measure.
- `Tray.lineBox` puts the box 24 px above the pen, and it follows the pen.
  With no room above, as with a tray at the top, the box goes 24 px to the
  side away from the hand.
- The eraser's hold uses the same box. `PEN.md` says it.

**The fixture:** 5 scenarios in `Tray.feature`. They replace "the line
shows where the pen entered wider" and "the line stays there".

## Intention (2026-11-29): the vertex shader cuts the curves

Anna zoomed in on Hershey text and saw straight pieces. The CPU cut each
cubic once, within 0.02 pad units of the chord, and a zoom did not cut it
again. At zoom 8 a piece of a letter was 12 px long, and the line turned
12° at each joint. Anna asked for the cut on the GPU.

- A stroke of lines goes to the GPU as its cubics, one instance for each
  cubic. The vertex shader puts the points on the curve. The number of
  pieces follows the zoom, so a zoom never builds the buffer again.
- A disc at each end of each cubic makes the round joins and the round
  caps.
- The effects keep their `Ink` struct: `along`, `born`, the normal and the
  stroke's number.
- The hit tests read the cubics, not triangles.
- Out of scope: the paint areas of Latin Modern stay polygons.

**The fixture:** `Painting.feature` changes. Its text says the instances
and the cut on the screen. "A curve's ribbon stays within 0.02 of the
curve" becomes 4 scenarios on the cut and the zoom. The 4 scenarios on a
vertex become scenarios on the ink at a place, with 2 more inside a
curve. 1 scenario on the live stroke is new. The lab shows a circle at zoom
8 for the eye.

Anna agreed on 2026-11-29 to fold two more parts into this work. lea-d1
measured a long rendu at 17 fps, and the fps halves when the ink out of
view doubles. The R-tree of 2026-11-08 was deleted with the canvas painter
on 2026-11-14, and nothing culled after it.

- A frame draws only the ink that meets the view, found by an R-tree.
- The file's table gives each band the box of its ink.

**The fixture, more:** 5 scenarios on culling in `Painting.feature`. 3
scenarios on the band boxes in `Ink.feature`, not yet agreed.

## Technical (2026-11-29): curves on the GPU, culling, band boxes

**Order of the build.** Culling first: it works on today's mesh, and lea
can measure it at once. Then the curves on the GPU. Then the band boxes.

**Culling**
- `Rtree.res` comes back from `551a092^`. It is dynamic: insert, remove,
  search. Ribbons inserts a stroke when it adds the stroke, and builds the
  tree again with the buffer. No loose list is needed.
- A stroke's box is `Ink.lineBox` grown by its widest half width. A paint
  area's box is its outline's box. The tree holds both kinds.
- The painter asks the tree when the view, the canvas size or the strokes
  change. It keeps the answer until the next change.
- The hits become ranges, sorted by start. Two ranges join when they
  touch, or when fewer than 64 curves lie between them.
- The buffer stays in the order of the strokes. Translucent ink needs that
  order to blend right.
- Moving strokes keep their own pass and are drawn whole.

**Curves on the GPU**
- `Curve.res` holds the math once, in ReScript: the point and the
  direction at `t`, the count of pieces, the length, and `along` at `t`.
  The GLSL repeats it. The scenarios test `Curve.res`. A test checks that
  the shader text holds the same constants.
- The count of pieces is Wang's formula on the screen:
  `n = ceil(sqrt(3 / (4 tol) × max |P0 − 2P1 + P2|, |P1 − 2P2 + P3|))`, with
  `tol` a quarter pixel. A straight curve gives 1 piece.
- A curve has 16 pieces at most. When it is fitted, the CPU splits a curve
  in two until Wang's formula gives 16 or less at zoom 8 and a pixel ratio
  of 3.
- The curves lie in an RGBA32F texture, 4 texels for each curve: the four
  points, the half width and the time at each end, `along` at the start,
  the length and the stroke's number. A second texture holds each stroke's
  color, depth, seed and total length. The shader reads them with
  `texelFetch`.
- A range is one `drawArrays` call. A uniform gives its first curve.
  `gl_VertexID` gives the curve, the vertex in it, `t` and the side. Each
  curve draws its strip, then a disc at its start; the last curve of a
  stroke also draws a disc at its end. Degenerate vertices join them.
- A disc is a polygon, not a square with `discard`, so the multisampled
  edge stays smooth. Its count of sides follows its radius on the screen.
- A vertex the curve does not need lies on the curve's end and draws
  nothing.
- The half width and the time go from one end to the other with `t`, as
  `Ink.along` does today. The normal is the direction turned by 90°. Where
  the direction is zero, the chord gives it.
- `along` inside a curve is Gauss–Legendre with 5 points, on the CPU for
  the length and in the shader for `t`.
- A straight line becomes cubics with their controls at the thirds. A dot
  is one curve of length 0 with its discs.
- The live stroke has its own two textures. A frozen curve is written
  once. The tail is written again at each move.
- The `Ink` struct of the effects stays as it is.
- Hit tests: `covers` asks the tree for the strokes near the point. Then
  it measures the distance to each of their curves. Paint areas keep their
  CPU mesh and `Area.covers`.

**Band boxes**
- A new tagged part 5 holds, for each band in the order of part 4, its
  left, top, right and bottom in quarters of a pad unit, rounded outward.
  The format number does not change.
- `File.band` gains `box: option<Ink.bounds>`. `File.bandsIn(table, view)`
  gives the bands that meet a view.

**Rejected**
- Instanced drawing: WebGL2 on iPad Safari has no base instance, so each
  range would bind its attributes again.
- A CPU cut done again at each zoom step: it builds the buffer again.
- A distance to the cubic in the fragment shader: it costs at each pixel,
  and a width that changes makes it hard.
- A packed R-tree with a loose list: the dynamic tree exists and was used.
- A buffer sorted by place: translucent ink would blend in the wrong
  order.

## Steps (2026-11-29): curves on the GPU, culling, band boxes

The steps are bound in `PaintingSteps.res` and `InkSteps.res`. The pen's
dev build fails until the build adds this API. `src/design` is a dev
source, so lea and proc still compile the pen.

- `Ribbons.parts(ribbons, ~view, ~moving)`: the ranges that meet the view.
- `Ribbons.areasIn(ribbons, ~view)`: the paint areas that meet the view.
- `Ribbons.curvesOf(ribbons, id)`: a stroke's curves, after the split.
- `Ribbons.inkAt(ribbons, spot)`: `{along, born, number}` where the center
  line passes nearest, if the ribbon covers the spot.
- `Ribbons.colorOf(ribbons, index)`: a stroke's color.
- `Ribbons.liveCurves(live)`, with `live.frozen` and `live.written`, the
  first curve the last move wrote.
- `Curve.pieces(cubic, ~scale)`: Wang's count for a quarter pixel, at most
  16.
- `File.encode(…, ~withBoxes=true)` and `File.band.box: option<Ink.bounds>`.

With stubs for this API, every step matched its scenario: 17 failed and
51 passed. Four new scenarios pass on the stubs alone (one call, no paint
area, a zoom, the live tail). The build must make them pass for a real
reason.
