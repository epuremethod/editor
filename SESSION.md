# Session

Step 1 of the session fills **Intention**, step 3 fills **Technical**. When
the session closes, any choice worth remembering is appended to
`DECISIONS.md` and this file is cleared back to exactly what you are
reading. See `CONTRIBUTING.md`.

## Handoff (2026-11-14): images, from minidoc

The minidoc session changed `Page.res` and `storage/Page.yaml`: an image
alone on its line is an atom (see `DECISIONS.md`). Its 7 scenarios pass.
Later work for the editor:

- The page writer writes an inline atom back with its bytes, so an image
  inside a sentence can be an atom.
- The editor takes a drop (`insertFromDrop`).

## Handoff (2026-11-09)

The markdown session is closed, on `pen-compass`, and its work is not committed.
`Editor.Page` reads a markdown file into a section and writes it back, and
minidoc's page editor uses it. The next sessions are in this order, and each
follows `CONTRIBUTING.md` from step 1.

1. Tasks in the core.
2. Edit the frontmatter.
3. maia uses the core: its notes read with `Editor.Page`, and its plan read
   through minidoc's blocks.

None of them has an agreed intention or fixture yet.

### The rule for placing a feature

The editor exposes the mechanics. minidoc's blocks expose a specific use of
them. maia is a client of minidoc's blocks. The owner stated this rule, and it
decides where the work goes.

### What the markdown session left open

- `~/git/minidoc` is on the branch `page-editor-blocks`. Commit `3dc943b` holds
  the earlier work. The changes after it are not committed, and `.maia/` is part
  of the next commit there.
- minidoc needs a new release of `@epure/editor` before it is published. The
  published `0.1.0-beta.2` does not have `Page`.
- A page still reloads after a save that gets a 409. The owner keeps the reload
  fix for now and does not want the merge for minidoc yet. A merge exists in
  `packages/tilia/src/view/Merge.res`.
- The browser test `Marks: typing at the start of a run does not extend it`
  fails, and it failed before the Backspace fix. Its cause is not known.
- Not tested: Safari and the iPad.

### Tasks in the core

No generic task system exists. `- [x] text` in the editor is an item whose text
starts with `[x] `. minidoc's `blocks/src/Plan.res` reads and edits `[x]`, `[/]`
and `[ ]` only inside `::: plan`. maia's `Plan.res` is a second reader of the
same lines, for its bar.

Proposal the owner accepted: a task is a list item with a checked state, one
more block form. On the port it is a GitHub task, `- [ ] text` or `- [x] text`.
The core gets an act that ticks a task and a shortcut that makes one. The view
draws a box that a click ticks. `::: plan` stays in minidoc's blocks, and its
stages and `[/]` are its specific use. Its todos can use the core's reading
later, and maia then reads the plan through minidoc's blocks and drops its copy.

### What the tables left open

- The design is the Tables part of `EDITOR.md` and the Table group on the
  Operations page. `DECISIONS.md` has the reasons.
- Not tested: Safari and the iPad, and a paste in a cell in a real browser.
- A conflict on a row draws its panels inside the table's markup, untested.
- Only the editor's tables on the Demo page have the drawn style. The site's
  other tables are unchanged.

### Working here

- Write to the owner in ASD-STE100 Simplified Technical English. Questions,
  proposals and long answers go in maia notes, one question each. The terminal
  gets one short line. The plan lists the work's todos, never the stages.
- Do not write Build code before the owner says "you can build". Commit only when
  asked: one line, present tense, starting with `Claude:`, no body, no trailers.
- `pnpm exec rescript` in `packages/tilia` can remove the core's dev `.res.mjs`
  files. Then `pnpm res:build` in `packages/editor` brings them back, or its
  suite fails with "No steps module found".
- Build the site with `pnpm run docs`, or `node src/build.mjs` in `docs` for the
  pages alone. Bare `pnpm docs` opens npmjs.com.
- The browser suite is `pnpm exec playwright test` in `packages/tilia`.
- The Edit tool drops trailing spaces from a replacement.
- `.maia/` is committed with the work. Leave `docs/package.json`,
  `docs/src/build.mjs` and `pnpm-lock.yaml` uncommitted. They are not part of
  this work.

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
