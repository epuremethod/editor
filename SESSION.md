# Session

Step 1 of the session fills **Intention**, step 3 fills **Technical**. When
the session closes, any choice worth remembering is appended to
`DECISIONS.md` and this file is cleared back to exactly what you are
reading. See `CONTRIBUTING.md`.

## Handoff (2026-11-15): the tray, a proposal (waiting for Anna)

Anna does not like the hold on the page that opens the tools. She asked
for a proposal of a floating palette with the tools and the colors: tap
selects, a long tap sets. The proposal is the section "Tray: a proposal for
the floating tools" of `docs/content/pages/PEN.md`. Nothing is built. The
section ends with five open points for Anna.

## Handoff (2026-11-15): review of `Page` against `Inline` (waiting)

Anna asked why `Page` is half of the editor, and then for a review. She
said to wait with the build. Nothing is changed in the code. maia note 62
holds the findings and the proposal.

**The size.** `Page` and the modules it needs have 3269 of the 6759
ReScript lines, and 34 kB of the 73 kB minified bundle. `Page` had 621
lines before the atoms and has 1245 now. `Page` is not a second parser of
marks: it reads no bold, no italic and no link. A cleanup removes 60 to 100
lines, not more.

**Two faults**, run in the built editor with the notation `$` for `latex`:

- `` A ball \`B $x$ ` is open. `` reads the formula, and the write gives
  `\{{a1}}` in its place. The formula is lost. `scan` obeys the backslash,
  and `outsideCode` does not, so it sees a code span around the reference.
- ``A ball ``B $x$ ` is open.`` reads no formula. The regexp `span` of
  `Page` sees a code span. `Inline` (`closing`) sees none, because a run of
  two backticks needs a run of two to close.

**Written two times, with `Inline`:** the rule for a code span, the
backslash, the regexp of a reference `{{id}}` (three forms, with different
characters for an id), and the guard `\{{`.

**Written two times, in `Page`:** four walks of a text outside code
(`escape`, `unescape`, `references`, `scan`; the write runs three in
sequence), the end of a fence (in `firstFrom`, `marking` and `cut`), and a
`$$` block (the shape `Formula` with no notation, and `noted` with one).

**Correct as it is:** `marking`, because braces cross empty lines, so the
atoms are marked before the cut. `cut`, `rebroken` and the lists are older
than the atoms.

**The proposal, not agreed:**

1. `Inline` gives the end of a code span from an index. `Page` uses it and
   loses the regexp `span`.
2. One walk in `Page` does the work of `escape`, `unescape`, `references`
   and `scan`, with the backslash rule in one place.
3. One function gives the end of a fence.
4. One regexp reads a reference, in `Inline`.

Write the two failing lines as scenarios first, and show them red. The
`Formula` shape is Anna's decision: without it, a host with no notation
reads a `$$` block as a paragraph.

**The package entries.** lea-radif-d7 asked for a build of
`packages/editor/dist`: it is built from `da2dfc7` (git-ignored). The
package has no `exports` map, as tilia, because ReScript consumers compile
in source with their own extension. A ReScript consumer compiles
`Editor.Page`, with no JS import. Plain Node cannot import a name from the
package (`main` is the CJS file, with no export names for Node); tilia has
the same fault. A cure, tested in the scratchpad and waiting for Anna in
maia note 61: `platform: "node"` on the CJS build in `esbuild.js`. Until
then lea's Node server imports `@epure/editor/dist/index.mjs`.
`"sideEffects": false` changes nothing, because `dist` is one file.

## Intention (2026-11-15): atoms in a file, for lea (built and committed)

**State on 2026-11-15.** An agent built the atoms and the ids, at Anna's
request. `Page.read` takes `~formats`, `~notations`, `~base` and `~mint`;
`Page.write` keeps its signature; the package exports `Identity`. 51 new
scenarios in `storage/Page.yaml` pass: 772 pass and 34 fail in
`packages/editor`, and the 34 are the numbered lists. The agent wrote the
fixture before the code, but it never ran the scenarios red. Not built: the
radif module move, a notation in the clipboard, and a block atom inside a
callout, which stays one opaque atom. `packages/editor/dist` is not
rebuilt. `DECISIONS.md` has the entry. A forgotten `}}` takes the text up to the next
`}}` of the file. lea-radif-d7 has the commit id.

lea's teacher writes the text of a course section from Markdown with
formulas, in Node, and reads it back. lea depends on `@epure/editor` for
this. Today the file loses an inline atom: it writes as `{{a7}}`, with no
value. A formula in a line stays text, and each read gives new ids. Anna
agreed to the mechanism on 2026-11-15. Nothing is built, and no fixture is
written.

- An atom has a form in the file. A block is `::: format`, the value,
  `:::`, as today. Inline, it is `{{format value}}`. The host names the
  formats it knows, as it does for `~blocks`. The form holds a value that is
  a string.
- A notation is a shorter spelling that the host adds, as data: a format, a
  start, an end, and whether it is a block. `$\pi$` is the same atom as
  `{{latex \pi}}`. The core knows no format and no math.
- The rules are the same for each notation. The longest start wins. An
  inline notation is tight and on one line. A backslash makes a delimiter
  text. Code keeps its text. A start with no end is text.
- The inline form `{{format value}}` can hold several lines. It runs from
  `{{format` to its close, across the ends of lines and across empty lines.
  The value keeps its line breaks, and the core does not read it. So
  `{{muse`, `= time:2/4`, `|`, `clef:treble 'sa/2}}` on four lines is one
  inline atom, a clef in a sentence. With no close in the rest of the file,
  the start is text. A notation such as `$\pi$` stays on one line. Anna
  asked for this rule on 2026-11-15, and for empty lines after she tried it.
  One walk over lines, `firstFrom`, finds the close of a `:::` block, of a
  fence, of a block notation and of open braces.
- The section holds only `{{id}}` in the block and the atom apart. A
  notation exists only in a file and in the clipboard.
- `Page.read` takes the ids from the host. A write over a section keeps the
  id of a block that stays (`Identity.read`), and of an atom whose format
  and value stay. The package exports `Identity`.
- `port`, `stored` and `written` of `@radif/editor` move to a module that
  Node imports with no `@tilia/editor`.

Order: the radif module, then the ids, then the atoms in a file. Anna has
not answered on the order (maia note 54).

Before this work, 34 scenarios failed in `packages/editor`, all on numbered
lists (on hold). The 3 of `table.yaml` and the 1 of `whole.yaml` are not
stable: they failed in one run and pass in the others.

## Intention (2026-11-13): numbered lists (on hold)

The course states steps in order: the axioms of a topology, the steps of a
proof. Today a numbered list in a file is opaque, and the editor cannot make
one. This session adds the numbered item as a block form. It serves the
person who writes the course and reads the file in another markdown tool.

- A numbered item is a block of the form numbered, and it holds its number.
  A list starts at the number of its first item, as in markdown, and the
  items under it take the next numbers.
- A number, a dot and a space make one, and so does Cmd-Shift-7. Enter,
  Backspace, move, delete, copy and paste behave as markdown users expect.
- A numbered item takes a box: `1. [ ] ` is a numbered task.
- The file reads a list that starts at any number, and writes the numbers
  the items show.

The fixtures are `operations/numbered.yaml` and the numbered scenarios of
`storage/Page.yaml`.

## Handoff (2026-11-15): pen palettes, snapshot, lea's asks

Anna names the pen's pickers by a letter: P is All colors (Compass), R is
Ring, N is the new palette Steps. Teacher has no letter.

**Committed.** `55f70ac`: `pad.snapshot(~x, ~y, ~width, ~height, ~scale)`
gives a PNG of a rectangle of the pad as base64, for lea. 140 pen tests
pass. Not checked: the iPad, the dark theme.

**The website's pen work is committed**, at Anna's word on 2026-11-15, with
the palettes M and B, wet paper and the pressure trial.

- Files: `docs/assets/lanes.js`, `palettes.js`, `style.css`, `teacher.js`,
  `docs/content/config.yaml`, `docs/content/pages/PEN.md`, the new
  `docs/scripts/reach.mjs` (it makes every number of the Pen page, about
  25 s), and `.maia/`. Deleted: `references.js`, `riley-red-dominance.jpg`,
  `compass-search.mjs`, `palette-extract.mjs`.
- Strength is a share of the strongest chroma. The third value is a tone:
  0.5 is each hue's strongest lightness. A weak color keeps its lightness
  on the hue ring, a strong color keeps its kind. A strength move keeps the
  lightness.
- R opens each ring as a whole circle that holds its range once.
- P keeps the halving ladder. N moves one value by a regular notch for each
  stroke, and halves the notch on a turn back.
- One selector holds P, R, Teacher, N, M and B. The art palettes, Watercolor,
  Fan, Gaps and the Color settings level are gone. Five lanes stay.
- `PEN.md` also holds the Snapshot section, which goes with this commit.
- Build the site with `pnpm run docs`.

- Mix, M, is a new choice of the selector, built on 2026-11-15 in
  `lanes.js` only. A lane is a blob. A ring around it holds white, black,
  five tubes and the five blobs. The direction is the color to add, and the
  distance is the amount. `blend` makes the mix. See the Mix section of
  `PEN.md`. Anna has not tried it. The letter M is Claude's choice.

- Board, B, is a new choice of the selector, built on 2026-11-15 in
  `lanes.js` only, at Anna's request. A board of paint shows on the page. A
  finger moves it. The pen lays its color on it, a stroke between two paints
  mixes them, and a tap or the lift of a stroke takes a color. The try
  stays in local storage (`lanes.try`). Six boxes under the paint hold
  brushes, a width and an opacity. The width cell of the croquis now sets
  the opacity too, with a move to the side. A hold opens the lanes and the rings
  of R. See the Board section of `PEN.md`. Anna has not tried it. Anna keeps
  Mix.

- Wet paper is a switch of the settings ring, built on 2026-11-15 in
  `lanes.js` only, at Anna's request (maia note 58). The paper holds paint
  in cells of 2 px under the ink. The brush has a color and a load: a pick
  fills it, and an empty brush only mixes. See the Wet paper section of
  `PEN.md`. Anna has not tried it. The switch is also the last box of the
  board. The switch to wet turns all the strokes into paint (`flatten`). A
  hold on a box of a brush sets its width and opacity with no ring. Under Board a finger tap on the
  paper hides or shows the board, on both papers. Under Board the
  tools open from a hold on the board only, and the eraser removes the
  paint of the board. The box
  before the switch says what the brush has after a stroke of paint: keep
  its paint with a full load, clean, or refill with the last pick. On wet
  paper the pressure of the pen sets the width of the brush, from 1/16 to 4
  times the pen's width. The width is the pen's width times (pressure / 0.163)^1.7
  (`WET.press`), from the seven lines of Anna's trial of 2026-11-15. Safari repeats 0.08 at
  the start of a contact: the page skips it. The bar shows the pressure. The pressure is
  smoothed over 120 ms (`WET.calm`). A box of the board turns the pressure on
  or off. While it is on, ink strokes follow it too: each point keeps a
  width `w`, a share of the stroke's width.

- The Pressure trial section of `PEN.md` (`mountTrial` in `lanes.js`)
  records how Anna presses for seven dot sizes. It keeps every sample in
  local storage (`pressure.trial`) and gives the record as JSON. Her first
  record, 28 dots with the dots shown, gave the curve of `WET.press`. Her
  second record, 54 dots, showed that a tap presses twice as hard as her
  writing (maia note 59). So the trial now records lines too. Her record
  of seven lines, one pass with the marks shown, gave the curve. More lines
  with the marks hidden can move it.

- The board has a canvas of its own and can leave the paper. The canvas of
  the rings reaches 400 px past the paper (`OUT`) and takes no touch. The
  bar has a switch for the cells of the paint: 2 px, or one pixel of the
  screen (`fine`). With screen pixels the paint is not stored. The bar
  has a "full window" button that puts the stage over the whole window.

**Open with Anna.**

- N's second layer and stroke counts, R's whole circles, the weak hexagon
  form: her review with a pen.
- P's second layer is white, black, grey and a repeat: keep it or not.
- The pen package still has the old pickers. The work is to mirror the
  website in `packages/pen` (`Rings.res`, `Color.res`, `Palette.res`), and
  to keep the `watercolor@1` brush readable. It waits for her go.

**lea's asks.**

- Palm rule: Anna refused it ("the bug is not this"). No code changed.
- A pencil contact left no ink after a delete, and the pen told its
  settings at the lift. Two candidate causes, not proved: the hold (5 px
  for 330 ms opens the rings and drops the stroke; a choice at the lift
  tells the settings), or a pencil down on a control (`Browser.onControl`),
  which the pad ignores. lea's journal (`~/.config/lea/freezes.log`) now
  writes the down's target, `pad.outcome`, the tool and the rings' state.
  The session lea-f4 sends the next case.
- Atoms in a file: see the Intention of 2026-11-15 above. Anna agreed to
  the mechanism (maia notes 55 to 57). She has not answered on the order
  (note 54). She said not to build yet.

## Handoff (2026-11-14): images, from minidoc

The minidoc session changed `Page.res` and `storage/Page.yaml`: an image
alone on its line is an atom (see `DECISIONS.md`). Its 7 scenarios pass.
Later work for the editor:

- The page writer writes an inline atom back with its bytes, so an image
  inside a sentence can be an atom.
- The editor takes a drop (`insertFromDrop`).

## Handoff (2026-11-12)

The session on review, block selection, comments and tables is closed, on
`main`. Its work is committed, except what "Not committed" lists. A fresh
session starts from here and follows `CONTRIBUTING.md` from step 1 for new
work. A direct request to fix or make something is the go-ahead to build,
with the scenario written first.

### What this session committed, in order

- `61eacda` The pen keeps strokes and live points out of tilia's tracking.
- `59169c8` and `a90a5bc` The core refactor: block helpers (`replace`,
  `splice`, `update`), `Diff`, `Fields`, and `Behavior`, one description of
  each form that the edits read. Paste is split into `adopt`, `flatten`,
  `pasteText` and `pasteBlocks`. The typing rules moved from the steps and the
  view into the core.
- `af985fb` The Operations page: sections in alphabetical order, minidoc
  drawings on the cards, and tables drawn as one grid.
- `28c16a5` Block selection: a display is a whole block. The first click selects
  it, the second opens its pane, the third closes it. A drag from it continues
  the selection.
- `6190cc2` Comments: the kind `comment` is a removable callout. The view's
  prop is `~removable`, and the core edit is `Edit.removeCallout`.
- `6089696` Cell selection with an Alt drag, grid paste, copy of table rows
  with their header, Up and Down to the end of a cell, and a click beside a
  table placed in its row.
- `b19f68e` Bold or italic over a selection whose edges are spaces is removed.

`DECISIONS.md` has the reasons for blocks, comments and cells.

### Not committed

- **Enter in the last cell of a row.** Built and green, not committed: Enter
  anywhere in the last cell of any row, header included, inserts an empty row
  under it with the caret in its first cell (`Edit.enterCell` and `rowUnder`).
  Enter on an empty last row still leaves the table. Its work is in
  `table.yaml`, `Edit.res`, `OPERATIONS.md` and `EDITOR.md`; the last two
  also hold one line of the minidoc rename.
- **The release pass**, made by the minidoc session with the owner's approval:
  the suffix `.mjs` in the four `rescript.json`, `.gitignore`, the html, spec
  and vite files, and the packaging of `@epure/editor` and `@tilia/editor`
  (`package.json`, `esbuild.js`, `src/index.js`, `src/index.d.ts`, README,
  LICENSE, `pnpm-lock.yaml`). The minidoc session proposed an entry for
  `DECISIONS.md`, "Every package compiles with the suffix `.mjs`". The owner
  has not answered yet. It suggests 0.1.0-beta.3 for both packages, after
  `@tilia/react` 6.0.2 is published.
- **The minidoc rename** in the docs: `@minidoc/core` and `@minidoc/blocks` in
  `docs/package.json`, `docs/src/build.mjs`, `docs/src/dev.mjs`, the imports of
  `docs/src/operations.mjs`, `CONTRIBUTING.md`, `README.md` and one line of
  `EDITOR.md`. minidoc's folders are now `packages/core`, `packages/blocks`
  and `packages/live`.

Ask the owner how to commit these. The last check of the whole tree passed:
editor 706, pen 103, tilia 157, radif 44, docs 5.

### Next, in the plan

- Cells: Shift-click extends a cell selection, and bold over selected cells
  marks the cells, not the text between the two corners.
- The host's block with no space: `:::model` and Enter or a space make it.
- Comments as a separate layer, anchored to a range, were set aside for later.

### Open

- The browser suite (`pnpm exec playwright test` in `packages/tilia`) has 3
  failures in the host's `tikz` block scenarios. They are thought to fail
  before this session's work too. Not confirmed.
- A click beside a table puts the caret in the row level with it. A click
  elsewhere between blocks still leaves the browser's caret there, and a letter
  typed there is lost.
- Not tested: Safari, the iPad, and a drag inside minidoc's shadow root.
- The 409 reload in minidoc's page editor and the failing browser test
  "typing at the start of a run does not extend it" are still open from
  2026-11-09.

### The rule for placing a feature

The editor exposes the mechanics. minidoc's blocks expose a specific use of
them. maia is a client of minidoc's blocks. A kind name, such as `comment`,
is the host's; the edit and the prop are the editor's.

### Working here

- Write to the owner in ASD-STE100 Simplified Technical English. Questions,
  proposals and long answers go in maia notes, one question each. The terminal
  gets one short line. The plan lists the work's todos, never the stages.
- Commit only when asked: one line, present tense, starting with `Claude:`, no
  body, no trailers. Commit `.maia/` with the work.
- Other sessions (minidoc) may edit this repo. Commit only the files of the
  work named. When a file mixes two pieces of work, stage a version of it
  built from the working file, with `git hash-object -w` and
  `git update-index --cacheinfo`. Then test the staged tree alone in a
  `git worktree`. Link `../minidoc` beside the worktree for the docs.
- Playwright: launch with `chromium.launch({channel: "chrome"})`. The bundled
  browser is not installed.
- `pnpm exec rescript` in `packages/tilia` can remove the core's dev `.mjs`
  files. Then `pnpm res:build` in `packages/editor` brings them back, or its
  suite fails with "No steps module found".
- Build the site with `pnpm run docs`, or `pnpm run check` in `docs`. Bare
  `pnpm docs` opens npmjs.com.
- The Edit tool drops trailing spaces from a replacement.

---

# The pen session, on hold

The text below is the handoff of the pen session. The sessions above do not
change it.

## Intention of the pen session

Give the user a pen to keep math studies in lea, and to test all the color
inputs on the iPad. The palettes are extracted and validated. What remains is
the move from the Pen page into `@epure/pen`: Ring, Fan, Compass, the lanes, the
Color ring and the 36 palettes. All inputs move for now, to gain experience with
each one.

The move also solves two problems. Drawing with transparency or paint is slow.
The saved format loses colors and takes too much space.

The package is a sketch and nothing will be released, so it needs no new tests.

A Teacher stroke follows the theme of the person who reads the drawing. A
teacher writes on the light theme, and a student on the dark theme still sees
correct colors.

## Technical of the pen session

This session writes no fixtures. The design of the file and of the painting is
the Storage section of `docs/content/pages/PEN.md` in `~/git/editor`. Read all
of it. It holds the vocabulary, the layout of the file and the layers.

- Work in `~/git/editor-pen`, on the branch `pen-scrub`. That branch does not
  contain `main`. Agents do not merge, so read the prototype from `~/git/editor`.
- A brush turns pen points into curves, fitted or not, and lays the ink along
  them. It stores no data of its own. A stroke cannot change its brush.
  `pen@1` fits. Watercolor is a brush with an opacity of 0.45.
- What the person saw is what the file keeps. Each curve is fitted once and is
  never fitted again.
- A curve freezes as soon as the 3 points after its window exist: the condition
  in `Ink.stream` becomes `tail + window + reach <= count - 1`. The tail is at
  most 15 points.
- The file is binary. Each band is compressed alone. It holds only curves or
  straight pieces. Coordinates are in quarters of a pad unit.
- The file can grow without a new format number. Tagged parts have a byte
  length, so an app skips what it does not know. Pressure, time, altitude and
  azimuth are optional channels after the curves, with the same rule.
- `Ink.point` records altitude and azimuth only when a brush asks for tilt.
- The app turns time on, with `File.encode ~withTime`. The rings have no switch for it.
- The table of inks holds the colors of each cell and lane as `#RRGGBBAA`, so
  the file alone gives the same drawing on any version of the app. Each entry
  starts with a fallback color, so an unknown kind still draws.
- Paint on layers, as the Painting part of the page says. An R-tree on the boxes
  finds the strokes of a zone, and only that zone redraws.
- Under Teacher, the first ring is the whole choice.
- One wrapper holds the ink layers and has the blend, so a new line is on top.
- The finished canvas has a margin of a quarter of the view on each side.
- A stroke drawn with no chosen color uses the theme's text color and follows
  the theme.

Rejected: SVG with group opacity for Watercolor, because the cost grows with
each stroke. A brush that owns its data, because an unknown brush could not
draw. Saved raw points, because the file must keep what the person saw.

### lea

Do not change the `lea` repository. The user has not approved it yet. lea reads
`Pen.Pad.stroke` and its `raw` field, and `Pen.Ink.bounds`. Keep those names, so
that lea still compiles. Until lea changes, it saves raw points and refits them
when it loads. The final report must say so.

The user's order: once the pen and the file are validated, first migrate the
exercises saved in lea to the new file, and then update the lea app.

The first migration is done: 14 tries in `topologie` and `edo` have a `try-N.pen`
beside their `try-N.json`. Pressure and time are kept. A raw point lies at most
1.18 pad units from the curves. lea still reads and writes the JSON, so any try
written after 2026-11-08 must be converted again before the app changes.

## Steps

1. Change `Ink.stream` and add the brushes `pen@1` and `watercolor@1`, which give
   curves.
2. Add the file: encode and decode, the tables, the bands, optional time and
   pressure, and an older file of raw points that is fitted once when it loads.
3. Paint on canvas: the finished canvas, the live group, the moving layer, the
   R-tree and the zones. Keep SVG for the selection box and the rings.
4. Move the rings, the inputs, the palettes, the stroke kinds and paint areas.
   The app gives the theme to the pen.
5. Make the playground save and reload a drawing with the file, so the user can
   test on the iPad with `pnpm dev`.

## Handoff (2026-11-08)

### Where things are

In `~/git/editor`, on the branch `pen-compass`, with changes that are not
committed:

- `docs/content/pages/PEN.md` is the Pen page. It describes the agreed design.
- `docs/assets/lanes.js` is the prototype, with `SYMBOLS` for the icons. Take its
  behavior and its numbers. Do not copy its structure.
- `docs/assets/palettes.js` holds the 36 palettes and the color of each family.
  `docs/scripts/palette-extract.mjs` generates it. Do not edit it by hand. The
  package needs a copy of this data.

In `~/git/editor-pen`, on `pen-scrub`:

- The package is `packages/pen`. Check `Ink.res`, `Pad.res`, `Gesture.res` and
  `ScribbleView.res` first.
- `src/playground` is the demo. The user opens it on the website, which maia
  serves on the iPad. After a change to the pen, rebuild it from `packages/pen`:
  `pnpm demo --outDir ~/git/editor/docs/dist/pen-demo`. `docs/dist` is not in git.

Leave `docs/package.json`, `docs/src/build.mjs` and `pnpm-lock.yaml` of
`~/git/editor` as they are. They are not part of this work.

### The agreed design

**Rings.** A pen held still for 330 ms from its first contact opens the first
ring. A finger does not open it. The tolerance is 5 px. The rings leave no ink.
The default input is Compass. It has eight cells of 45°,
glued around a center. The cell's inner radius is 16 px and its outer radius
is 46 px. Five colors of the current palette are at the top, bottom, lower
left, left and upper left. The Palette cell is upper right, the width directly
right, and More lower right. A left hand mirrors every ring. A wedge opens on
its first touch, where it highlights.

Every other ring is a center hexagon with up to six glued neighbors: corner
radius 18 px, centers 31.2 px apart. More is always at the lower right. A ring
with no More leaves that place empty, except the rings of six families and six
palettes, which need all six places. No circles. A ring opened by a touch
appears 12 px ahead of the finger, so one move does not cross two rings.

**Tools ring.** Undo top, redo upper right, More lower right, paint bottom,
pen lower left, eraser upper left.

**Settings ring.** Hand top, Theme bottom, Color lower left, Global upper
left. A switch flips when the finger touches it, once for each contact, with
no lift. The Hand switch stays at the top because a mirror does not move it.

**Color ring.** It chooses the input: Ring, Fan or Compass. The Form switch and
the Gaps switch change Ring and Fan.

**Compass strokes.** A stroke counts past 23.4 px from the center of a group,
and the next group opens on the hexagon it reached. A lift gives the hexagon
under the finger. A stroke back is a stroke like the others: it takes the
color shown behind. Each direction moves one value: up and down the lightness,
upper right and lower left the strength, lower right and upper left the hue.

| Stroke | Lightness | Strength | Hue |
|---|---|---|---|
| 1 | 0.223 | 0.1263 | 45.43° |
| 2 | 0.1013 | 0.0874 | 31.92° |
| 3 | 0.0607 | 0.0641 | 20.82° |
| 4 | 0.0348 | 0.0485 | 6.8° |
| 5 | 0.0191 | 0.0233 | 4° |

After the fifth stroke, each stroke moves half as far. The lightness stays
between 0.12 and 0.98. The strength is reduced until the color fits sRGB.

**Palettes.** Six families of six palettes. A touch on the Palette cell opens
the families, a stroke opens the palettes, and a stroke shows the five colors,
with the lower right place empty. A lift on a color chooses the palette and
the color. A lift in the center of that last ring chooses the palette and
keeps the ink. The next hold shows the chosen palette, and it stays across a
reload. Each family has its own color. Each family and palette has its own icon.

**Strokes.** A Compass stroke keeps its own color. A Teacher stroke keeps its
cell, so it changes with the theme. A Watercolor stroke has 45% opacity and is
drawn whole, so it stays even where it crosses itself. Strokes that overlap get
deeper: multiply on the light theme, screen on the dark one.

**Theme.** In the prototype, a switch changes the theme and the background
(`#fbfaf7` and `#17171a`). In the package, the app gives the pen its theme.

### Risks

- A cut must keep the pressure of each piece of a stroke (`Ink.res`).
- `mix-blend-mode` on a canvas and the deflate API have not been tested on the
  iPad. The file must still read if deflate is missing.
- A zoom redraws the whole view, so it can be slow on a large drawing.
- Existing scenarios in `packages/pen` describe the six slots and the dots. When
  the move replaces that behavior, update or delete those scenarios.
- The two Bridget Riley works in `docs/assets` and in the references are under
  copyright. The user chose to show them. Ask for permission before the page is
  public.

### What was checked

The build is in `~/git/editor-pen`, on `pen-scrub`, and it is not committed.
`pnpm test` in `packages/pen` passes: 51 scenarios. Fifteen older scenarios about
the six slots and refitting were deleted, and the others were updated. A scratch
copy of lea compiles against the package, and its 140 tests pass.

The round trip on the user's ink is exact to the quarter-unit grid, and a second
encoding is byte-identical. A file with an unknown part, channel, ink kind and
brush still draws. Headless Chrome drove the rings, the palettes, the theme,
watercolor, zones, moves, pan and zoom, and save and reload. A pen move stays at
0.2 ms at the 95th percentile with 1,200 watercolor strokes, without GPU time.

Not verified: everything on the iPad, the blend over a PDF, the compression API on
Safari, tilt from a real pen, and a long session of real writing. Until lea changes,
it saves raw points and refits them at each load.
