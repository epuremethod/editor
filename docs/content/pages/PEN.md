# Pen

This page proposes how the pen chooses its color and its width. Each
proposal below is a prototype: try it with the mouse, a finger or the pen.
The inputs are built in `@epure/pen`.

## Demo

This is `@epure/pen` itself. Its palette is the tray of
[Wells](#wells-w-a-tray-of-tools): tap a well to take its color or its brush, and hold the pen
on a well to open its ring. A hold on the page opens nothing, and the pen draws its dot at the
press. The mouse counts as the pen. A finger drags the tray, and the pen drags it by its grip.
A new pad starts with the tray hidden. A finger tap on the page shows it three rows above the finger, with the marked well over it, and the next one hides it. A reload keeps it hidden or shown.
The Settings cell opens the hand and the theme. The Picker cell goes through R, P and T. Under
P, a hold on a well opens the hexagons of All colors in place of the ring. Under T, the first
row shows the Teacher colors. The drawing saves itself in this browser. The bar shows the size
of its file.

Not in the pen yet: the rest of Compass, the mixing surface and wet paper. The first ring
with its lanes, the ring of tools, the ring of settings and Turns left the pen on 2026-11-16.
The sections below keep them as prototypes.

[**Open the demo**](./pen-demo/index.html) on a page of its own, or use it here.

<iframe class="lab-frame" src="./pen-demo/index.html" title="pen demo" loading="lazy"></iframe>

## Lanes

Hold one finger still for a third of a second. A ring opens around it, with
no gap. Five colors are glued around the center on the strong side. The
Palette cell is at the upper right, the width is directly right, and More is
just below it. Move into a lane and lift to
choose it. Move through a lane and on, and a deeper level opens from the
point where you entered it. The lift chooses what the finger reached.
Lift in the middle, and nothing changes.

A path of the hand is always the same choice, so the hand learns it, as it
learns a letter. After a few days you choose without looking. The red line
in each prototype is that path: a branch of the tree you drew.

A lane keeps the last color, width and opacity chosen in it. So the pen you
made is one short move away the next time. The first time you choose a lane,
it takes the width and the opacity you have.

All five colors are free. The text color and the accent start with the colors
of the theme. A stroke keeps the color and the width it was drawn with. A new
color or width serves only the strokes after it.

A right hand reaches the left side of a ring best, and the right side
worst. So the first colors take the strong side, with the first one directly
left. The width takes the weak spot, directly right, because it needs no
aim: touch it, then move up or down. A left hand mirrors the rings.

Touch More, and the next ring opens at once, just ahead of the finger. Every ring
after the first is a center hexagon with up to six glued neighbors. More is
always at the lower right, and a ring with no More leaves that place empty. The
tools have the pen at the lower left, paint and the eraser beside it, undo at
the top and redo at the upper right. The More of that ring opens the settings:
the Form switch at the lower left, the Hand switch at the top, the Paper
switch at the upper right and the Theme switch at the bottom. The Paper switch
chooses strokes or wet paper: see
[Wet paper](#wet-paper-paint-on-the-whole-page). The Theme switch changes the background
between light and dark, and the text color follows it. A touch on a switch flips it at once, with no lift. Every ring mirrors
for a left hand. The settings have no More: lift in the middle to leave them.

Paint is a filled stroke. Draw the outline of an area, and the area fills
with the color, behind every line. The outline closes itself. The eraser
cuts the area as it cuts a line.

The width works the same in every proposal. Touch its cell to enter it,
then move up
for a wider line and down for a thinner one. Each 36 px doubles or halves
the width, in four steps, with no widest line. The pen's path shows as a line in the
current color, at the width and the opacity it is choosing, and the lift erases
it. The width shows in black on
white in the top corner away from the hand: top left for a right hand, top
right for a left hand. The color preview stays on that side too.

The eraser has a width of its own, 12 at first. Choose it, then drag: it cuts every line it
crosses and removes the ink under it. A pen hold on the eraser shows the line of
its width above the pen, at the zoom of the page. Up widens it and down thins it, as for a well. The lift
sets the width and chooses the eraser. The pen keeps its own width. A color
brings the pen back.

The pen draws, and a finger never draws. Circle lines with a finger, from an
empty place: the finger paints an area over the ink, and the lift selects what
it circled and shows the box and the red cross. Start the circle sideways. A
tap selects nothing, and clears the selection. While something is selected,
any drag moves the selection, wherever it starts; tap first to select again.
A touch never selects a line: only a loop selects. The red cross sits just
outside the box, at its bottom right corner for a right hand and its bottom
left corner for a left hand. Tap the red cross with a finger or the pen to
delete the selection. With nothing selected, a finger that
starts mostly up or down from an empty place scrolls the page, and a quick lift lets it glide on.
A touch stops the glide. The prototype below scrolls this page the same way,
with no glide. The mouse works as the pen.

## Scroll or loop

With nothing selected, one finger either scrolls or circles, on ink or
not. It waits before it chooses, because a finger wobbles where it touches.

1. The finger touches. A lift before 6 px is a tap.
2. Past 6 px, the drag is undecided. It records its path, and the page does
   not move.
3. At 20 px from where it touched, the finger chooses, and keeps the choice
   until it lifts. A move mostly up or down scrolls: the scroll starts from
   that point. Any other move circles: the loop takes the recorded path,
   from where the finger touched.

A lift before the choice does nothing. While something is selected, a drag
moves the selection at 6 px and does not wait.

```states One finger
touch undecided scroll
tap move loop

touch -> tap  lift
touch -> undecided  {6 px}
touch -> move  {6 px with a selection}
undecided -> scroll  {20 px up or down}
undecided -> loop  {20 px sideways}
```

## Shader effects

The pen animates its ink with shaders. An effect is a list of passes, drawn
in order over the pad. A pass acts on each stroke, on the particles, or on
the whole pad. The host writes the passes in GLSL, and the pen puts them into
its shaders. Nothing runs on the CPU: the shaders read the time and the
strokes, and compute the rest.

There are two kinds of use. A live effect plays while the pen writes, such as
sparks at the pen's tip. Another plays for a moment, such as the field around
the strokes while the teacher checks an exercise in lea. lea defines both,
and its preferences turn each one on.

### Try the effects

Each card paints the same line with one effect. Its shaders are under it.
Write on a card with a finger, the pen or the mouse: the effect takes your
strokes too. **Start again** sets `u_start` to now.

<div class="shaders"></div>

### The passes

- **`Ink`** is the pen's own drawing, as without an effect.
- **`Ribbon`** draws the lines again. `grow` widens the ribbon on each side,
  in CSS pixels, for room around the ink. Its vertex hook moves the ribbon,
  and its fragment hook paints it.
- **`Particles`** draws `count` small quads. Its vertex hook gives each
  particle its place, size, color and life, as a function of its number and
  the time. The physics lives in the hook: a speed, a gravity, a bounce.
- **`Screen`** reads all that the passes before it drew, as a texture, and
  draws the whole pad again: a warp, a blur, a glow.

A pass has its own `start` and its own `blend`: over, add, multiply or
screen. `ScribbleView` takes the passes as `effect`.

```rescript
// While the teacher checks: the field under the ink, then the ink, then a
// light over it. `start` is the time the check began.
let check = (~start): array<Pen.Effect.pass> => [
  Ribbon({grow: 34., start, fragment: field}),
  Ink,
  Ribbon({start, fragment: reading}),
]

<Pen.ScribbleView pad effect={check(~start)} />
```

### The hooks

```glsl
// A ribbon pass: either hook, or both.
void vertex(inout Ink k);
vec4 fragment(Ink k);

// A particles pass: the vertex hook is needed.
Spark spark(int id);
vec4 fragment(Spark s, vec2 uv);

// A screen pass: `below(at)` reads what is drawn, premultiplied.
vec4 fragment(vec2 at);
```

`Ink` tells a fragment, or a vertex, where it lies on its stroke:

| Field | What it holds |
| --- | --- |
| `center` | the point of the stroke's line, in pad units |
| `normal` | the stroke's normal there |
| `at` | the point of the fragment, in pad units |
| `along` | the distance from the stroke's start, in pad units |
| `total` | the stroke's length, in pad units |
| `across` | -1 to 1, from one side of the ribbon to the other |
| `dist` | the distance out of the ink, in CSS pixels: 0 inside it |
| `width` | the ink's half width, in CSS pixels |
| `seed` | the stroke's number |
| `born` | the time the pen wrote this point, in seconds |
| `color` | the stroke's color |

Every hook reads these uniforms and helpers:

| Name | What it gives |
| --- | --- |
| `u_time` | the time now, in seconds, on the clock of the pen's events |
| `u_start` | the time the pass started |
| `u_grow` | the pass's room around the ink, in CSS pixels |
| `u_origin`, `u_zoom` | the view |
| `u_pointer` | the pen's tip while it writes: x, y, and 1 |
| `u_dark` | 1 on a dark page |
| `u_host` | four numbers of the host's, set with `pad.host = (a, b, c, d)`: 0 until then |
| `point(i)`, `u_pointCount` | the points the pen wrote on this page, in order: x, y, time, stroke |
| `pointAt(t)` | the last point written at or before the time `t` |
| `stroke(seed)` | a stroke's length, and the times of its first and last points |
| `screenOf(at)` | a point of the pad on the screen, in CSS pixels |
| `hash`, `noise`, `fbm` | noise |

### How the pen draws them

A ribbon pass draws the same curves as the ink. Its vertex shader reads from
them how far along its stroke a vertex lies, the stroke's number, the time the
pen wrote it and the stroke's normal. Only a stroke the pen writes on this page
keeps its times. A stroke from before has
none, so a live effect does not play on it. Two float textures hold the
strokes and the points written on this page. A particle finds its point by a
binary search on the time.

While an effect has a pass other than `Ink`, the painter draws on each
animation frame. Without one, it draws on change, as before. A screen pass
first copies the canvas to a texture. A pass that does not compile draws
nothing, and the pen logs why.

### Costs

- A redraw on each frame while an effect is on: on the iPad, this uses the
  battery.
- Over a PDF in glaze mode, the layer multiplies: a light aura does not show
  on white paper. lea keeps the PDF's ink without effects.
- A ribbon pass does not draw the paint areas.

## Backdrop

The host can lay images under the ink, on the pen's own canvas: the tiles
of a PDF, for example. The pen draws them in the same frame as the ink. So
the page follows the finger as the ink does, and it stays sharp when the
host gives finer tiles at a large zoom.

```rescript
// lea lays the tiles of a page, coarse ones first, finer ones on top.
pad.lays(Some({
  paper: "#e9e6dd",
  tiles: [{key: "p1/0/0-0", image, x: 0., y: 0., width: 256., height: 256.}],
  kept: ["p1/1/0-0"],
}))
```

- A tile's rectangle is in pad units. Its image is an `ImageBitmap`, a
  canvas or a loaded image.
- The pen sends an image to the GPU once for each key, with its smaller
  levels. It lets go of the images whose keys are neither in `tiles` nor in
  `kept`.
- The paper fills the canvas, so the canvas is opaque.
- In glaze mode, the ink multiplies the backdrop in the canvas, and the CSS
  blend is off. Black print stays black under a highlight. On a dark theme,
  the ink screens the backdrop.
- `pad.lays(None)` takes the backdrop away, and its images go.

The playground lays a printed page with `?backdrop`.

### Snapshot

The host can ask a picture of a rectangle of the pad. lea sends one to the
teacher when a student speaks about a part of a page.

```rescript
// The rectangle is in pad units, and the scale is the pixels for one unit.
let picture = await pad.snapshot(~x=100., ~y=50., ~width=300., ~height=200., ~scale=2.)
```

- The picture holds the paper, the backdrop and the ink, blended as on
  screen. It holds no shader effect, no ring and no selection mark.
- The answer is a PNG as base64, with no `data:` prefix. Here it is 600 by
  400 pixels: a size rounds up to whole pixels.
- The answer is nothing when no pad is on screen, when the rectangle is
  empty, or when the GPU refuses the size.
- The pen draws the tiles it has. A coarse tile is drawn enlarged.
- With no backdrop, the ink is on a transparent ground: the page is the
  host's, so the pen cannot draw it.

In the playground, **snapshot** opens a picture of the view.

## Touch listeners of the host

On the iPad, Safari stops every touch of the page, the pencil's and the
fingers', when the page has a listener that Safari must wait for at each
move of a touch. The freeze comes after a rest of the pencil, about once in
ten rests. The hover goes on, the page stays alive, and the touches come
back after a moment with no touch.

So a host that shows the pen follows one rule. It sets no listener that is
not passive for `touchmove`, `gesturestart` or `gesturechange`, on any
element that lies under the pen's surface on the screen. An element that is
not around the surface in the document counts too, when the surface lies
over it.

```js
// Safari waits for this listener at each move: the pencil freezes.
board.addEventListener("touchmove", move, { passive: false })

// Safari does not wait.
board.addEventListener("touchmove", move, { passive: true })
```

To stop Safari's scroll and zoom, the host sets `touch-action: none` in its
CSS. A listener for `touchstart` that is not passive is safe: Safari decides
its gestures at the start of a touch. The pen itself answers only
`touchstart`, `touchend` and `dblclick`.

The pen sees a freeze in the hover of the pencil. Each lost touch shows as a
stop of the hover: a pause of 90 to 600 ms, after which the hover goes on 2
to 100 px away. Five stops in a row, with no contact of the pen between
them, mean that the touches are frozen. The pen then warns once in the
console, with the rule above. `pad.touchesFrozen` is true from the fifth
stop until the next contact of the pen, so a host can show it too. The pen
hears the hover only over its surface, and a mouse never counts.

## Try it

<div class="lanes"></div>

Hold still and touch More twice to reach the settings. The Form switch, at the
lower left, changes the rings between smooth and hexagons, and it flips on
contact. The Palette cell chooses between the lanes, Mix, Board and the palettes of Compass:
see [Palettes](#palettes). The bar shows the settings, and they stay across a
reload. So do the lane, the Compass color and the tool: a reload ends only the
eraser.

The bar has a **full window** button. It puts the stage over the whole
window, and the page behind does not scroll. So a drawing problem shows with
no page that moves under the hand. The same button, or Escape, brings the
page back. This is not the full screen of the browser: its own bars stay.

A swatch and a short line of ink show the color the lift gives, with the
width and the opacity of its lane. They stay in
one place, on the side away from the hand. Lift close to the point where you
entered, and the lane keeps its color. The colors are in OKLCH, and every
color that a selector gives fits the screen.

## Width

The width cell steps through widths from 0.0625, with no upper limit. The
table below stops at 192, and the steps go on after it in the same way. Each
octave holds four equal steps, so a step grows with the width: 0.125 from 0.5,
0.25 from 1, 0.5 from 2, and on. The pen moves 9 px for one step, after 12 px
that change nothing, and 36 px doubles the width. Up is wider and down is
thinner.

The scale shows every width, the thinnest at the bottom. On the left is the
distance the pen moves up from the thinnest. The distance is drawn at twice its
length, so a label fits beside each step. Each bar is as long as its width, at
100% zoom.

<div class="widths"></div>

## Ring: forking

A color has three values: its hue, its strength and its lightness. The rings
measure the last two by what the eye sees in each hue.

- **Strength** is a share. At 0 the color is grey. At 1 it is the strongest
  color that the screen shows at that hue and that lightness.
- **Lightness** is a tone, from 0 at L 0.12 to 1 at L 0.98. **A strong color keeps
  its kind, and a weak color keeps its lightness.** At full strength, tone 0.5 is
  the lightness where the hue is strongest: about L 0.89 for a yellow and L 0.61
  for a blue, with straight lines to each end. At strength 0, a tone is the same
  lightness in every hue. Between, the two blend by the strength, along a smooth
  step.

So the three values make a full box: every color of the screen has a place in
it, and every place is a color of the screen. Full strength at tone 0.5 is the
most vivid color of each hue, and a strong tint or shade is the same kind of
color in every hue. A weak color keeps its lightness in every hue, as a painter
adds a touch of red and gets a touch of red.

A flat field shows only two values at once. So the rings fork without end:
hue, then lightness, then strength, then hue again. Each ring changes one value,
keeps the other two, and starts from the color the last one gave. The hue ring
keeps the strength and the tone, so a fluorescent yellow gives a fluorescent
color in every hue. The strength ring keeps the hue and the lightness, and the
tone follows: a vivid yellow at L 0.89 weakens to a light grey at L 0.89, and a
vivid blue to a grey at L 0.61. When the strength ring kept the tone, the yellow
went through olive to a grey at L 0.55. The lightness ring keeps the hue and the
strength.

The lightness where a hue is strongest bends sharply at the corners of the
screen's colors: red, yellow, green, cyan, blue and magenta. A hue ring showed
those bends as bands. So the page smooths that lightness over 12° of hue. Full
strength at tone 0.5 then keeps 98% of the strongest chroma on average, and 81%
at worst, at 142°.

**Ring.** Each ring is a whole circle from the moment it opens. The angle where
the finger crosses it picks the value. A straight line keeps the hue, then the
lightness, then the strength: it changes nothing. Go back into a ring to change
it again.

- The hue ring holds every hue once: one degree of direction is one degree of
  hue. A quarter turn to a side is 90° of hue, and the opposite hue is behind.
- The strength ring and the lightness ring hold their whole range once. **For a
  right hand, the right of the path raises the value and the left lowers it:**
  the top and the bottom meet behind, at a thin gap. A left hand mirrors it.

In hexagons, the hue ring has 12 cells, 30° apart. The strength and lightness
rings have 11: the value you have, and five steps to each end.

**A grey.** A grey has no hue to keep. Away from its own place, the hue ring
of a grey shows the most vivid color of each hue. The strength and the lightness
then move from there. Within one gesture, a grey, a black or a white that a ring
gave keeps the hue, the strength and the tone it had, so the next ring does not
jump.

## Reach

Before, the strength was a chroma: an amount of color, the same at every
lightness. But the screen holds the most chroma of a hue at one lightness, and
less on both sides. A yellow is strongest near L 0.87, a blue near L 0.45. So the
order hue, strength, lightness lost colors. The strength ring offered only the
chroma that fitted at the lightness the color had. The lightness ring then kept
that chroma, so it could only lose strength. With Gaps on, the hue ring also
closed every hue that could not hold the strength, and a strong color was
trapped near its own hue.

Three colors near the edge of the screen show it: a magenta `#c633d5`, a green
`#53d769` and a yellow `#fed030`. As a share, their strength is 0.87, 0.81 and
0.98. The yellow fits only between L 0.82 and L 0.88.

`docs/scripts/reach.mjs` measures every number of this section. The first
table gives the share of the sRGB gamut that one smooth gesture reaches: hue,
then strength, then lightness. It counts blocks of 0.04 in Oklab, as the maps
of the rules below do.

| From | Before | Before, Gaps on | Now |
|---|---|---|---|
| Dark text | 81% | 72% | 99% |
| Light text | 27% | 19% | 99% |
| Accent | 81% | 79% | 99% |
| Red | 87% | 65% | 99% |
| Blue | 88% | 67% | 99% |
| Amber | 67% | 46% | 99% |
| Middle grey | 86% | 75% | 99% |
| The yellow `#fed030` | 48% | 22% | 99% |
| The magenta `#c633d5` | 88% | 28% | 99% |

The measure samples each ring in 60 steps, so it misses a few blocks.

The second table gives the color nearest to the magenta, the green and the
yellow that one gesture reaches, as a distance in Oklab. 0.02 is one visible
step. Now, one gesture turns each ring to the color's own value: its hue, then
its strength, then its tone. That path lands on each of the three colors, from
every start of the first table.

| From | Before | Before, Gaps on | Now |
|---|---|---|---|
| Dark text | 0.007, 0.015, 0.055 | 0.007, 0.015, 0.109 | 0.000, 0.000, 0.000 |
| Light text | 0.187, 0.050, 0.031 | 0.213, 0.050, 0.031 | 0.000, 0.000, 0.000 |
| The yellow | 0.133, 0.004, 0.000 | 0.250, 0.004, 0.000 | 0.000, 0.000, 0.000 |
| The magenta | 0.000, 0.006, 0.043 | 0.000, 0.190, 0.168 | 0.000, 0.000, 0.000 |

**The hue ring from the yellow.** Before the tone, the hue ring kept the share
and the lightness, L 0.87. At that lightness, a red, a blue or a magenta has
little chroma, so the ring was pale away from yellow. The table gives the chroma
that the ring from `#fed030` gives, as a part of the strongest chroma of each hue.

| Hue | Share, keeping L 0.87 | Tone, as now |
|---|---|---|
| Red, 27° | 26% | 88% |
| Green, 150° | 97% | 89% |
| Blue, 255° | 30% | 96% |
| Magenta, 330° | 34% | 94% |

**The hue ring from a weak color.** A pale cream `#dfe0c3` has a strength of 0.20
at L 0.90. With the tone alone, its hue ring went to L 0.66 at the red of
`#a5867c`, a dull red-brown, and its lightness spread over 0.41 round the ring. Now
it stays at L 0.89 there, a touch of red, and its lightness spreads over 0.009.

So the Gaps switch is gone: no value is out of range any more.

**The ends of the lightness.** Before, the lightness stayed between 0.25 and
0.95. A grey at L 0.25 is `#222222`, at a contrast of 1.31:1 with pure black. A
grey at L 0.95 is `#eeeeee`, at 1.16:1 with pure white. Both look grey. Now the
lightness goes from 0.12 to 0.98, at tone 0 and tone 1, as in Compass. Those greys are `#060606` and
`#f8f8f8`, at 1.03:1 and 1.06:1: they look black and white. A wider range would
spend the ring on colors that look the same.

**Hexagons.** In hexagons, one gesture reaches a lattice: 12 hues, 30° apart, and
five steps of strength and of tone to each end, from the start. The lattice
reaches 15% to 38% of the gamut before, and 29% to 35% now. The magenta, the green
and the yellow stay up to 0.07 away. The hexagons are a quick choice, not a way
to every color.

Each map shows what one smooth gesture reaches. The maps read as the maps of
the rules below: the top view looks down on the gamut, with grey in the center
and the strength growing outward. The strip under it spreads the hue from left
to right and the lightness from dark to light.

<div class="gestures"></div>

## Compass: muscle memory

Ring starts from the color you have, so the same move gives a different
color each time. The hand cannot learn it. In Compass, each color has one
fixed path, from every color.

Under Compass, the first ring changes. Five colors of the current palette, glued
together, take the strong side around the center. The Palette cell, the width and
More keep their places from the lanes. A left hand mirrors the ring. The center
shows the color you have. Lift in the center to keep it.

Each Teacher color keeps the width and the opacity chosen with it, as a lane
does. A thin orange for corrections and a wide, faint green for a highlight
stay one move apart. The other palettes change their color on every path, so
they share the width you have.

A touch on the Palette cell opens the palette selector, from the lanes or from
Compass. It holds six cells: All colors (P) at the top, Mix (M) at the upper
right, Board (B) at the lower right, Ring (R) at the upper left, Teacher (T) at the lower left and Wells (W) at
the bottom. A left hand mirrors them. Lift
on a cell to choose it, or in the center to keep what you have. Ring brings back
the lanes and their rings. Mix keeps the lanes and changes their rings: see
[Mix](#mix-m-a-painters-palette). Board keeps the lanes and their rings, and
shows a board of paint: see [Board](#board-b-paint-on-the-page). Wells shows a
tray of tools: see [Wells](#wells-w-a-tray-of-tools). All colors and Teacher bring Compass with their
five colors.
The next hold shows the choice. A Teacher stroke remembers its cell, so it changes
with the theme.

The first stroke goes into a color. Lift after it for the plain color. Past 23 px,
seven hexagons open on that hue, glued together. A stroke goes from the center
of a group to a neighbor, and the next group opens on that neighbor. The lift
gives the hexagon under the finger.

Each stroke after the first moves one value of the box. Up is lighter and down
is darker. Upper right is stronger and lower left is weaker. Lower right turns
the hue clockwise and upper left turns it back. The strength moves as a share, so
a stroke up or down keeps a strong color strong. A stroke back is a stroke like the
others: it takes the color shown behind and opens a new group.

**A halving ladder.** Compass moves in the same box as the rings, so a stroke of
hue keeps the strength and the tone. The first stroke after a color moves half
the tone, 0.5; or the whole strength; or 36°, half the angle between two hues of
All colors. Each next stroke moves half as far as the stroke before. So the strokes
cut the box in halves, as a search in a sorted list does, and a path always gives
the same color. From full strength, the first stroke weaker gives the grey of that
tone, and the stronger cell repeats the color. The five colors and one stroke
after them give 28 different colors. So from a vivid color, the first stroke of
All colors gives white, black, grey, the same color and two hues 36° away: each
cell is far, and the next layer moves half as far again.

`docs/scripts/reach.mjs` measures Compass from All colors, before and now. Before,
All colors and the steps came from a search, and the steps were in chroma. The
distances are in Oklab: 0.02 is one visible step.

| Strokes after the color | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|
| Gamut covered, before | 3% | 14% | 55% | 92% | 97% |
| Gamut covered, now | 2% | 7% | 25% | 63% | 92% |
| Magenta, green, yellow, before | 0.037, 0.087, 0.129 | 0.025, 0.037, 0.068 | 0.024, 0.022, 0.026 | 0.020, 0.016, 0.023 | 0.013, 0.011, 0.006 |
| Magenta, green, yellow, now | 0.082, 0.106, 0.021 | 0.075, 0.106, 0.021 | 0.055, 0.085, 0.009 | 0.035, 0.030, 0.006 | 0.013, 0.018, 0.005 |
| Black, middle grey, white, before | 0.188, 0.028, 0.028 | 0.087, 0.006, 0.000 | 0.043, 0.005, 0.000 | | |
| Black, middle grey, white, now | 0.027, 0.107, 0.010 | 0.013, 0.050, 0.000 | 0.007, 0.001, 0.000 | | |

Now the yellow is within one visible step after three strokes, and the green and
the magenta after five. Black is within 0.013 after two strokes, where it was
0.087, and the middle grey within 0.001 after three. The ladder covers less of the gamut in three strokes than the searched
steps did, and almost as much in five. Numbers cannot say how a path feels: this
needs a test on the iPad.

## Steps (N): Compass by notches

Steps has no cell in the ring of the Palette cell now: Wells (W) took its
place. The code of Steps stays, and this section keeps its measures.

All colors reaches far in few strokes, but its cells change size at every stroke,
and the second layer offers white, black, grey and the same color. Steps has the
first ring of All colors and the same strokes, with regular notches. Its cells
keep their size, and a fine color takes more strokes.

Its five colors are the most vivid of five hues, 72° apart: red, yellow, green,
blue and magenta, in the places of All colors. The directions are those of
Compass. Up is lighter and down is darker. Upper right is stronger and lower left
is weaker. Lower right turns the hue clockwise and upper left turns it back.

One stroke moves one value by one notch: a quarter of the tone, a quarter of the
strength, or 18°, a quarter of the angle between two colors of the first ring.
So two strokes up from a vivid color reach white, two strokes down reach black,
four strokes to the lower left reach grey, and four hue strokes reach the next
color of the first ring. **The same way moves the same amount, and a stroke back
moves half:** each time a value turns back, its notch halves from then on. The
other two values keep their notches. A path always gives the same color.

A cell that would not change the color is empty: stronger at full strength,
lighter at white, darker at black, a hue on a grey, a strength on black or white.
A stroke into an empty cell changes nothing and opens no group.

`docs/scripts/reach.mjs` measures Steps. A strength stroke keeps the lightness, so
it moves the tone too: the colors do not fall on a closed grid, but a path still
always gives the same color.

| Strokes after the color | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 |
|---|---|---|---|---|---|---|---|---|
| Gamut covered, Steps | 2% | 9% | 22% | 47% | 72% | 89% | 96% | 98% |
| Gamut covered, All colors | 2% | 7% | 25% | 63% | 92% | | | |

| Strokes until within 0.02 of | Magenta | Green | Yellow | White | Black | Middle grey |
|---|---|---|---|---|---|---|
| Steps | 7 | 5 | 2 | 2 | 4 | 5 |
| All colors | 5 | 5 | 3 | 1 | 2 | 3 |

Steps needs more strokes than All colors for the magenta, 7 against 5, and for
white, black and the middle grey. It needs as many for the green. It reaches the yellow sooner,
because its yellow is near a cell of the first ring.

## Mix (M): a painter's palette

A painter does not choose a hue, a strength and a lightness. A painter has a
blob of paint, and adds some of another paint to it: some blue to a yellow,
some white to a red. Mix works this way. Choose it in the palette selector,
then try it in [Try it](#try-it).

**Blobs and tubes.** The five lanes are five blobs on the palette. A blob
comes from a tube or from a mix. A tube is a fixed color: white, black, and
the five colors of All colors.

**The ring.** Hold still and move into a lane. A ring opens around the
finger, with the blob in its center. Twelve colors are around it, each in one
direction that never changes. White is at the top and black is at the bottom.
The five tubes of color are on the strong side: from the top, red, yellow,
green, blue and magenta, as in All colors. The five blobs are on the weak
side, the text color at the top. A left hand mirrors the ring. Outside the
ring, an arc is a tube and a disc is a blob.

- **The direction is the color you add.** Up adds white, and down adds black.
- **The distance is the amount.** The center is the blob alone. The outer
  edge, 80 px away, is the other color alone. The amount grows as the square
  of the distance: half the way adds a quarter. So a small touch has room.
- **The lift keeps the color under the finger.** The ring shows that color at
  every place. The lane keeps the new blob.
- **A move past the outer edge takes the color whole.** This is a blob from a
  tube. A new ring opens there, around that color, and the next move adds to
  it.

A blob that a lane holds is a color to add in the next ring. So a mix can
go into another mix. The ring also holds the lane's own blob: a move toward
it goes back to the blob as it was. No other move takes paint out. One hold
adds one amount that you choose. For a second amount, lift, and hold again.

**The mix.** The lightness moves in a straight line from one color to the
other. The hue turns the short way round the circle. Each color pulls the hue
by its chroma, so white, black or a grey does not move it. The chroma is the
mean of two mixes. The first one follows the turn of the hue, and keeps the
chroma. The second one goes straight through Oklab, and loses chroma between
two hues that are far apart. Paint does the same: a mix is weaker than its
parts.

| Blob | Added | Result |
|---|---|---|
| Yellow | Half blue | A green at L 0.75, C 0.11, H 179 |
| Yellow | A touch of blue, 6% | A yellow that turns to green: H 106, C 0.17 |
| Red | Half white | A pink at L 0.81, C 0.11, H 27 |
| Red | Half yellow | An orange at L 0.77, C 0.16, H 56 |
| Red | Half blue | A purple at L 0.63, C 0.15, H 327 |
| Red | Half green | A dull yellow at L 0.77, C 0.16, H 87 |
| Grey at L 0.6 | A touch of red, 6% | A grey with some red: C 0.014, H 27 |

Mix has no form in hexagons: the Form switch does not change it.

**Not as paint.** Red and green paint give a brown, darker than both. Mix
gives a dull yellow, as light as the mean of the two. A model of pigments
would be closer to paint, and it is much more code.

## Board (B): paint on the page

Board puts a painter's palette on the page: a small rectangle that holds
paint. Choose it in the palette selector, then try it in [Try it](#try-it).
The board shows while Board is the choice, and hides under another choice.
It starts empty.

- **A finger moves the board.** Drag it from any place on it. The pen and
  the mouse move it by the grip at its top.
- **The board has a place in the window.** It goes anywhere in the window,
  also far from the paper, over the bar or over the text of the page. It
  cannot go out of the window, and a scroll of the page does not move it.
  Its rings show at every place.
- **A finger tap on the paper hides the board.** A second tap shows it
  again, at the same place. This is the same on strokes paper and on wet
  paper. A tap on the board itself does not hide it. The choice of Board in
  the palette selector shows it too. Under Board, a finger tap does not
  select a line of ink: circle the line with a finger. When something is
  selected, the tap clears the selection first.
- **A hold on the board opens the tools.** Hold the pen still on the paint
  of the board. The lanes open with their rings, as under Ring, and More
  leads to the tools. A hold on the paper opens nothing, so the pen can rest
  on the paper. This is the same while the board is hidden: a finger tap
  shows the board again, and the tools open from it.
- **The eraser cleans the board.** Choose the eraser, then drag on the paint
  of the board: the paint in its band goes. A tap removes one spot. The
  eraser has its own width, which a hold on it sets. A color brings the pen
  back.
- **The pen lays paint.** A stroke that starts on an empty place of the
  board lays the pen's color. A tap lays one dot. So the board holds as many
  dots of color as you want.
- **A tap on paint takes its color.** The pen then draws with it, on the
  page and on the board. A finger tap takes it too.
- **A stroke between two colors mixes them.** A stroke that starts on paint
  takes that paint. Along its way, the brush takes some of the paint under
  it and lays some of its own. One pass leaves a gradient from the first
  color to the second. Each pass back and forth fuses them more.
- **The lift of a stroke takes the color.** The pen takes the paint under it
  at the lift. Off the board, it takes the paint of the brush. So a mix is
  the pen's color at once, with no tap.

**Boxes of brushes.** Under the paint, the board has five boxes. A box holds
a brush: a width and an opacity.

- **A tap selects.** A tap on a full box gives its brush to the pen. A tap
  on an empty box puts the pen's brush in it.
- **A hold changes the brush.** Hold on a box, then move: up or down sets
  the width, and a move to the side sets the opacity. No ring opens. The
  lift puts the brush in the box and gives it to the pen.
- The box of the pen's brush has a dark outline. The width cell of the
  lanes changes the pen only, and the outline goes.

A box shows a line of its brush in the pen's color. A move up or down sets
the width, as on the width cell. Each 9 px to the left, after 12 px, takes
5% of opacity away, down to 5%.

**The pressure.** The sixth box, with a line that grows, is a switch: a tap
turns the pressure off, and a second tap turns it on. It starts on. While it
is on, the pressure of the pen sets the width of the line: see
[the pressure](#wet-paper-paint-on-the-whole-page). This is the same for ink
on strokes paper and for paint on wet paper. While it is off, each line has
the pen's width.

**The brush after a stroke.** The seventh box, with a drop, says what the
brush has after each stroke of paint on wet paper. A tap goes to the next of
three choices:

1. **Keep**, a drop half full. The brush keeps the paint it holds at the
   lift, and takes a full load of it. So a mix that the brush picked up is
   the paint of the next stroke.
2. **Clean**, an empty drop. The brush has no paint. It lays nothing on bare
   paper. It takes the color of the first paint it touches, then it mixes
   the paint that it crosses.
3. **Refill**, a full drop with a plus. The brush takes a full load of the
   color of the last pick. So each stroke starts with the same color. This
   is the first choice.

A pick fills the brush for the next stroke, under each choice. With Keep, a
brush with no paint stays with no paint.

**The Paper switch.** The last box, at the right, is the Paper switch. A
tap changes the paper between strokes and wet: see
[Wet paper](#wet-paper-paint-on-the-whole-page).

**The brush.** The brush is a disc of 10 px around the pen. It touches the
board each 2 px of its way. At each touch it takes 10% of the paint under its
center. Then it lays its paint: whole on an empty cell, and 20% on paint in
its center, less toward its edge. The paint is in cells of 3 px, 80 by 50.
The mix of two paints is the mix of [Mix](#mix-m-a-painters-palette): yellow
and blue give a green.

**Not built.** Undo does not change the board, so it does not bring back
paint that the eraser removed. The board does not scale.

**A reload keeps the try.** The lanes, the pen's color and width, the ink,
and the board with its paint and its place stay in this browser. The reset
button clears them. Undo starts empty after a reload.

## Wet paper: paint on the whole page

The board mixes paint in a small place. Wet paper does it on the whole page
of [Try it](#try-it). The Paper switch chooses **strokes**, as before, or
**wet**. It is the last box of the board, where a tap flips it. It is also
in the settings ring, at the upper right, where it flips on contact. The bar
shows it.

**On wet paper, all the drawing is paint.** The switch to wet turns every
stroke of ink and every filled area into paint, so the brush mixes the whole
drawing. One step of undo brings the strokes back. The pen then lays paint,
not strokes. After a switch back to strokes, the paint stays, and new
strokes of ink are sharp above it.

**The brush has a load.** The bar shows the color on the brush and its load.

- **A pick fills the brush.** A lane, a tap on the board, or the lift of a
  stroke on the board gives the brush its color and a full load.
- **A touch lays paint from the load.** On bare paper it lays the color of
  the brush. On paint it mixes the brush into the paint that is there.
- **The brush takes paint.** At each touch it takes some of the paint under
  its center. A full brush takes little. An empty brush takes most, 12% at
  each touch.
- **The load runs out.** A full brush is empty after 1500 px of strokes. An
  empty brush lays nothing on bare paper. It only mixes the paint that it
  crosses: it is a mixer. A new pick fills it again.

**The pressure sets the width of the line.** This holds for the brush on
wet paper and for the ink on strokes paper, while the pressure switch of the
board is on. A pen reports a pressure from 0 to 1, but a hand uses a small
part of that range. The width is a power of the pressure:

width = the pen's width × (pressure / 0.1)^1.7, from 1/16 to 4 times.

| Pressure | Width of the line |
|---|---|
| 0.02 or less | 1/16 of the pen's width |
| 0.03 | 0.13 times |
| 0.05 | 0.31 times |
| 0.07 | 0.55 times |
| 0.1 | the pen's width |
| 0.15 | 2 times |
| 0.2 | 3.2 times |
| 0.226 or more | 4 times |

The normal pressure, 0.1, is Anna's writing hand. On 2026-11-23 her lines
with pressure came out at 0.3 times the width of the lines without it, with
the normal at 0.163. A normal of 0.08 then made them too wide. On the trial
page, the two lines felt the same at 0.1.

The normal pressure is a setting of the pad, and 0.1 is its default. The
trial page of the playground, `pressure.html`, draws with a pen 20 units
wide. A switch turns the pressure on or off for the next lines, so a line
with the pressure lies beside a line without it. A slider sets the normal,
from 0.02 to 0.20. Each move of the slider draws the lines with the
pressure again at once. The normal that makes the two lines as wide is the
writing hand's. The page keeps only the slider's value, in the browser.

The power comes from Anna's [pressure trial](#pressure-trial) of
2026-11-15, with an Apple Pencil in Safari. She drew seven lines, one for
each width, with the marks shown. The last row gives the curve of the trial,
with the normal at 0.163:

| Width asked | 1/16 | 1/8 | 1/4 | 1/2 | 1 | 2 | 4 |
|---|---|---|---|---|---|---|---|
| Pressure of the line | 0.015 | 0.041 | 0.087 | 0.129 | 0.158 | 0.219 | 0.354 |
| Width that the curve gives | 1/16 | 0.10 | 0.34 | 0.67 | 0.95 | 1.65 | 3.7 |

- **A line has seven levels.** Each width took a pressure of its own, in
  order. So the hand controls the width of a line.
- **A dot has about four levels.** In 54 dots, the three smallest sizes took
  the same pressure, near 0.06, and the two largest took the same, near
  0.45. A dot of 12 px took 0.27, where a line of 12 px took 0.16. So the
  curve comes from the lines, and a dot comes out larger than a line.
- **Inside one line, the pressure moves.** The highest tenth of a line was
  1.2 to 2 times its lowest tenth. The slow follow of the brush hides most
  of it.
- **The record is small.** Seven lines are one pass. More lines, with the
  marks hidden, can move the two numbers of the curve.

**The start of a contact is not a measure.** Safari gives the pen one value,
0.08, for the first 12 to 30 ms of each contact. The page waits for the
first value that differs, when it comes in the first 50 ms. The line starts from that pressure, and the points
before it take it. Before this rule, no dot could be smaller than the dot of
0.08.

The brush is never thinner than 1 px. The width follows the pressure along
the stroke, slowly: the brush takes 120 ms to go about two thirds of the way
to a new pressure. So the tremble of the hand does not show in the width. A
mouse and a finger have no pressure: they count as normal. The last line of
the bar shows what the browser reports for the contact: the kind of pointer,
its pressure now, the most of this contact, and the widths of the brush for
both.

A stroke of ink keeps a width for each of its points, as a share of its own
width. So the eraser, a move, a reload and the switch to wet paper keep the
shape of the line. A stroke drawn with the switch off, with a mouse or with
a finger has one width.

The pen's width is the width of the brush at the normal pressure. The opacity is
how much a touch lays: half of the brush's paint in the center at full opacity, less toward
the edge. The mix is the mix of [Mix](#mix-m-a-painters-palette).

The eraser takes the paint off its band, and it cuts the ink as before.
Undo and redo bring the paint back, for the last 30 steps. A reload keeps
the paint.

**Cells of 2 px or pixels of the screen.** The bar has a switch, "paint:
cells of 2 px" or "paint: screen pixels". With screen pixels, one cell of
paint is one pixel of the screen: half a px on a Retina screen. The paint is
then as sharp as the ink, and a thin line keeps its width. The switch keeps
the paint that is there: each new cell takes the paint under its center.

Screen pixels have costs. On a Retina screen this stage has 16 times more
cells, about 1.6 million.

- A reload loses the paint: it is too large for the storage of the browser.
  The ink, the board and the settings stay.
- Undo keeps the paint of 3 steps, not 30. The switch itself removes the
  paint from the steps of undo.
- A touch of a wide brush changes 16 times more cells. On a computer, one
  move of a brush of width 48 took 1.3 ms, against 0.3 ms with cells of
  2 px. An iPad is slower.

**What wet paper costs.**

- The paint is in cells of 2 px, so a thin line of paint is soft. The cell
  under the pen takes the whole touch, so a thin line is as dark as a wide
  one, and about one cell wider than its width. Ink is sharp at every width.
- No stroke is kept. A finger cannot select, move or delete a line of paint.
- The file is an image. This prototype keeps 4 bytes for each cell: about
  400 kB for this stage, with paint or not.
- Each step of undo keeps a copy of the whole paper.
- `@epure/pen` needs a shader to do this at the size of a page.

## Pressure trial

The pressure of a pen is a number from 0 to 1, but a hand uses a small part
of that range, and not in equal steps. This trial records how a hand presses
for a size, so that the curve from pressure to width can come from measures.

<div class="pressure-trial"></div>

Each lane shows one size, from 1/16 of 12 px to 4 times 12 px. The first
button chooses what you make: **lines** or **dots**. A dot and a line do not
press the same, so the page keeps them apart.

- **Lines.** The head of a lane shows a line of its width. Under the head,
  draw a line down the lane: press as you would to get that width, and keep
  the pressure steady. Draw about five lines in each lane, from the thinnest
  to the widest, then once more in any order.
- **Dots.** The head of a lane shows a dot. Under the head, make dots: press
  as you would to get a dot of that size.

The second button hides or shows the marks:

- **Hidden** is the first state. A line leaves a thin trace and a dot leaves
  a small cross, the same at every pressure. So the hand shows what a size
  feels like, and it does not adapt to the curve of the page.
- **Shown with the curve** draws each mark at the size that the curve of the
  page gives. A line follows the pressure slowly, as the pen does. Use it
  after the first pass, to see if the curve reaches each size. The record
  keeps which state each mark had.
- A finger does nothing here. The mouse makes a mark at pressure 0.5, to try
  the page.

The page keeps each contact: lines or dots, its lane, the kind of pointer,
its tilt at the start, and every sample: its time in milliseconds, its
pressure and its place. It asks the browser for all the samples between two
events. It does not count the value that Safari repeats at the start of a
contact.

- **The pressure of a dot** is its hardest pressure.
- **The pressure of a line** is the median of its pressures, without the
  first 15% and the last 15% of the line, where the pen lands and lifts.

The head of a lane shows the number of its marks and the median of their
pressures. The table gives, for each size, the median, the quarters, the
least and the most, and the median time of a contact.

The record stays in this browser across a reload. **Copy the record** puts
it on the clipboard as JSON, and **download the record** saves it as a file.
Give the JSON to the session that works on the curve. **Remove the last
one** and **clear** act only on what the first button shows, lines or dots.

## Wells (W): a tray of tools

The hold on the page that opens the tools is not pleasant enough. The board
shows a better way: a small thing that floats, that a finger moves, and that
a finger tap hides. Wells puts the tools on such a thing, the **tray**, and
the page keeps one use: to draw. "Palette" already means a set of colors, so
the tray takes another word.

Choose **W** in the ring of the Palette cell, at the bottom, then try it in
[Try it](#try-it). Under Wells no ring opens on the page, so the **W** button
of the bar leaves Wells: a click shows a hidden tray, or else goes back to
the palette before. The button also enters Wells.

**Two needs, one tray.**

1. **Tools and brushes.** Colors to take, brushes to take, undo, switches
   and modes. This is the tray itself. It is small: two rows of wells and
   one row of tools.
2. **A painter's palette.** A place to mix paint. This is the paint of
   [Board](#board-b-paint-on-the-page). The tray shows it above its rows
   while the B cell is on.

```
┌───────────────────────────────────────────────┬──┐
│                                               │  │
│              mixing surface (B)               │  │
│                                               │  │
├─────┬─────┬─────┬─────┬─────┬─────┬─────┬─────┤  │
│ ███ │ ███ │ ███ │ ███ │ ███ │  ·  │  ·  │  ·  │ g│  wells
├─────┼─────┼─────┼─────┼─────┼─────┼─────┼─────┤ r│
│  ╱  │  ╱  │  ╱  │ ▬▬▬ │  ·  │  ·  │  ·  │  ·  │ i│  wells
├─────┼─────┼─────┼─────┼─────┼─────┼─────┼─────┤ p│
│undo │redo │erase│water│press│ drop│  B  │  R  │  │  tools
└─────┴─────┴─────┴─────┴─────┴─────┴─────┴─────┴──┘
```

A cell is a square of 36 px. A row has eight cells. The tray is 306 px wide
and 108 px high, and the mixing surface adds 180 px above it.

**The tray is sober.** It is under the eyes all the time. It is flat, with
thin lines and grey symbols, in the light theme and in the dark theme. Only
the paint has color. A symbol is dark, with a short line under it, while its
switch is on. An empty cell shows one small dot.

### The wells

The sixteen wells all work the same. A well holds a color, a brush, or the
two. One rule says what a well gives: **a well gives what it shows.**

| The well holds | It shows | A tap |
| --- | --- | --- |
| a color | a square of the color | the pen takes the color and keeps its brush |
| a brush | a grey horizontal line, with its opacity, and the width in small numbers | the pen takes the brush and keeps its color |
| a color and a brush | a diagonal line in the color, and the width in small numbers | the pen takes the color and the brush |
| nothing | one small dot | the well takes the pen's color |

**The line is a sign of the width.** Its thickness grows with the logarithm
of the width: 1 px up to a width of 0.5, 14 px for a width of 1600 and for
each wider one. So the thinnest line shows, and the widest still looks like
a line, diagonal or horizontal.

A well with a brush writes the width at its bottom right, in few
characters: `.0625`, `1.25`, `32`, `800`, `1.6k`. The number has no
background. It is dark on the light tray and white on the dark tray.

The eye sees the difference before the tap. A well has an outline when the
pen has all that the well holds.

The tray starts with the five colors of the lanes, three grey brushes and
one highlighter: a wide amber line at 35%.

### The ring of a well

A hold of the pen on a well opens the ring of hues at once. The hold is
short, 150 ms: the pen on a well has no stroke to wait for. A lift with no
move is a tap, so a slow tap also selects.

The pen is in the middle of the band of the ring, on the well's color. The
circle goes down from the pen. It goes up when the window has no room below.
So no first move chooses a direction.

A move along the band changes the color. A move out of the band keeps the
hue and opens the next ring, as under [Ring](#ring-forking). An empty well
and a grey brush start from the pen's color. The lift sets the well and the
pen. A lift inside the circle keeps the well's color.

### The tools of a well

A double tap of the pen on a well opens its tools: a second touch within
300 ms of the tap. Six hexagons open around the pen, glued to the hexagon
under it. A left hand mirrors them.

```
                 wider
        clear             more
                  pen
        less            pressure
                thinner
```

- **Wider and thinner** set the width of the well's brush.
- **More and less** set its opacity.
- **Pressure** turns the pressure of the well on or off.
- **Clear** removes all that the well holds. The lift on it empties the
  well.

**Wider, thinner, more and less.** The place where the pen enters the
hexagon is the start. The line of the brush shows above the pen, in the
well's color, and follows the pen, so the pen never hides it. The line
shows at the zoom of the page: what shows is what the stroke will be on the
screen. A width of 3 at zoom 2 shows 6 px wide, and a thin line shows thin.
The width that the well keeps is in pad units, so the same drawing has the
same width on the page at every zoom. With no room
above, the line shows on the side away from the hand. The distance from the start sets the amount, in any direction. Each
9 px is one step. Four steps double or halve the width, with no widest
line. A step of opacity is 5%, from 10% to 100%. The brush starts from the
well's brush, or from the pen's when the well has none. The hexagon that
the pen entered first holds until the lift: a move over another hexagon
changes nothing. So wider never changes the opacity, and more never changes
the width. The lift sets the well and the pen.

**Pressure.** The lift on it turns the well's pressure the other way. A
well with no pressure takes the opposite of the pen's. The pen takes the
well's new pressure.

**Settings.** With wet paper, settings takes the place of pressure. A move
onto it opens pressure and the drop around it. A move onto the drop opens
keep, clean and refill. The lift on one of them puts it on the well and on
the pen. The lift on one that the well has removes it from the well.

**The well shows its options.** A well can hold the pressure and the drop,
with or without a color and a brush. A tap gives them to the pen with the
rest. Each one is a small sign in a top corner of the well. The pressure is
at the left: a wedge for on, a bar for off. The drop is at the right, with
the same sign as in the tools. A well with no sign leaves the pen's
pressure and drop as they are.

### A change with a selection

While lines are selected, a change of color or width goes to the selected
lines only. The pen keeps its own color, width and opacity, and the wells
keep what they hold. A tap on a well gives the selected lines its color, its
brush, or both. A move on the ring, on the hexagons, or in wider, thinner,
more or less redraws the selected lines as the pen moves, and the lift
keeps the last look as one step of the history. A cancel of the pen gives
the lines back their look.

The tray shows the look of the selected lines. When they share one color,
width and opacity, the wells that hold it have the outline, and wider,
thinner, more and less start from it. When the selected lines differ, the
change starts from the pen's width and opacity and goes to all of them. The
ring still opens on the well's color. A double tap on a well opens its
tools and leaves the selected lines as they were.

A tap that clears the selection gives the tray back the pen, as it was
before the selection.

### The other gestures

- **A tap on a tool** does its action or changes its switch.
- **A hold on Undo or Redo** repeats the step, after 330 ms.
- **A finger drag moves the tray.** The pen and the mouse move it by the
  grip. The grip is on the side of the hand that writes, so the pen reaches
  it and does not cross the cells.

A finger tap on the page hides the tray, and a second tap shows it at the
same place. A hold on the page opens nothing. So the pen has nothing to wait
for: its dot shows at the press, and the line goes on from it.

**The tray has a place in the window.** It goes anywhere in the window, also
far from the paper, over the text of the page. It cannot go out of the
window. A scroll of the page does not move it. It goes away only while the
whole paper is out of the window. The board of Board (B) has the same rule.

### The picker and the tools

The picker cell, the last of the tools, names what changes the color of a
well:

- **R** opens the rings of [Ring](#ring-forking). They open toward the first
  move away from the well.
- **P** opens a group of [Compass](#compass-muscle-memory) at the pen, from
  the well's color. The three discs are past the group.
- **T** shows the five Teacher colors in place of the first row of wells.
  They are fixed: a hold opens nothing on them. A stroke of a Teacher color
  follows the theme. The wells come back with R or P. The second row keeps
  its wells, with the rings.

**Tools.** From the left:

1. **Undo** and **Redo.** A hold repeats the step.
2. **Eraser.** A second tap, or a tap on a well with a color, brings the pen
   back. A hold sets its width.
3. **Water.** The Paper switch: strokes of ink, or wet paper.
4. **Pressure.** The pressure of the pen sets the width, or not. This is the
   state of the pen: a well with a pressure sign changes it.
5. **Drop.** The brush after a stroke: keep, clean or refill. A tap goes to
   the next one. A well with a drop sign changes it.
6. **B.** Shows the mixing surface, or hides it.
7. **Picker.** R, P or T. A tap goes to the next one.

### The mixing surface

While B is on, the paint of the board is above the rows. It moves and hides
with the tray. Its rules do not change: the pen lays paint, a stroke between
two colors mixes them, and the lift takes the color. A tap on an empty well
then keeps the mix. A hold on the paint opens nothing. Without B, the tray is
three rows and hides little of the page.

### More cells later

The tray is data: a place, a list of surfaces and a list of rows. A row is
a list of cells, and a cell has a kind and a value.

- **A new tool** is a new cell of a known kind. Its kind gives it the
  gestures.
- **A new option of a well** is a new hexagon of More and a new sign.
- **A new kind of cell** says four things: how it draws, and what a tap, a
  hold and a move do.
- **A new surface** is a new switch beside B, and a surface above the rows.
- **A host can remove a row:** lea can show only the wells with T and the
  tools.

The room is the limit: the tools row is full, and each new row hides 36 px
more of the page. Three cures are possible, and none is built: a row that
folds to a thin line, a row with pages that a finger swipe turns, and rows
that the person puts in order.

### Not built

- Undo does not change the tray: a well that Clear emptied does not come
  back.
- A full well cannot take the pen's color in one gesture: Clear, then a tap.
- A hold on a switch does not show its choices.
- Mix (M) and Steps (N) have no cell on the tray.
- The lanes, the rings of tools and the palette selector stay under the
  other palettes. Wells does not use them.
- A real pen and a finger have not tried the tray. A mouse did.

### Open

- **The signs** are 7 px wide. A well may need a larger sign, or fewer
  options.
- **A tray that docks.** The tray could stick to the top or to the bottom
  edge of the window. Today it only stays where the person puts it.
- **Ink.** Water chooses between ink and paint here. A separate ink switch
  could put a line of ink over wet paper.
- **The size of a cell.** 36 px is good for the pen. A finger is surer on
  44 px.

## Palettes

The Palette cell opens a ring of six choices: All colors (P), Mix (M), Board (B), Wells (W), Teacher (T) and Ring (R). Wells took the place of Steps (N), which has no cell now. A palette has
five colors and a symbol. The symbol helps a person who cannot see the color.

All colors starts Compass from the strongest color of five hues: red, magenta,
blue, green and yellow. Its strokes reach the rest of the box: see
[Compass](#compass-muscle-memory). Steps starts from the same kind of five colors
and moves by regular notches: see [Steps](#steps-n-compass-by-notches). The Teacher
palette is fixed.
Counter-clockwise from 12 o'clock, it holds the text color, the theme's accent as
a contrast color, an orange, a purple and a green. The contrast color sits at 10
o'clock, next to the text color. The orange stands for the teacher's red. The text
color changes with the theme, and the other four stay the same. The orange, the
purple and the green stay apart for a reader with protanopia, deuteranopia or
tritanopia. They are lighter than text: on white, their contrast is between 2.7:1
and 3.5:1. An app can give each Teacher color with `--pen-teach-main`,
`--pen-teach-contrast`, `--pen-teach-orange`, `--pen-teach-purple` and
`--pen-teach-green`, and Teacher then draws with them. A stroke keeps its stored
colors for a page that gives none. A Teacher stroke remembers its cell, so a
drawing follows the theme of the person who reads it. Under Teacher, the first
ring is the whole choice: a stroke past a color opens no next group.

<div class="teacher-picker"></div>

**The palettes of art works are gone.** Compass had 36 palettes in six families,
with colors taken from works of art. `docs/scripts/reach.mjs` measures the 34 of
them that were neither Teacher nor All colors, 170 colors in all:

- 152 of the 170 colors had a near twin, under 0.04 in Oklab, in another palette.
- 57 of the colors were greys. The median strength was 0.38 of the strongest
  color, and only 5% of the colors were at 0.9 or more.
- Inside a palette, the hues spanned a median of 55°. So a first ring offered
  few hues.
- Two strokes from any of them came no nearer than 0.047 to the magenta.

So the palettes repeated each other, sat far from the edge of the screen, and
did not lead to the strong colors. The Watercolor family drew at 45% opacity. The
pen has its own opacity now, so that family only repeated it.

## Compass: rules for the six colors

The first stroke chooses from the five colors of the palette. From the second stroke, a rule
makes the six colors from the color in the center of the group.

This section compares eight rules from the five colors of All colors. Halving ladder
is the rule of Compass. Every rule moves the strength as a share.
The page starts on green, where small changes are easiest to see. Choose another
hue with the buttons. Each row is a path of
five strokes. Each group shows the colors that the rule offers, with the chosen
cell outlined. The text under a group gives the lightness, the strength and the
hue of its center. The last hexagon is the color at the end of the path.

Under the paths, each rule has one gamut map for each number of strokes. A map
starts from the five colors of All colors, and it holds every color that a lift can stop on.
The top view looks down on the gamut: the center is grey, and strength grows
outward. A faint cell has only a few of its lightness levels. The strip under it
spreads the hue from left to right and the lightness from dark to light. A
narrow column at its left shows the greys. The pale background is what the rule
does not reach.

The text under a map scores it:

- **Covered** is the share of the sRGB gamut that the rule reaches, in blocks of
  0.04 in Oklab, about two visible steps. The bar shows the same share.
- **Colors** counts the different colors, in cells of 0.02 in Oklab, about one
  visible step.
- **Repeat** is the share of paths that land on a color that another path reached.

A good rule has a long bar, many colors and few repeats in few strokes.

<div class="compass-rules"></div>

## Storage

This section describes how the pen saves a drawing. `@epure/pen` reads and writes this
format. lea does not save it yet.

### Words

| Word | Meaning |
|---|---|
| Stroke | One line, from the moment the pen touches to the moment it lifts |
| Pen point | One position that the pen reports: its place, pressure and time. A stroke has about 52 of them. |
| Fit | The step that replaces the pen points of a stroke with smooth curves |
| Curve | One smooth piece of a stroke: a start, two control points and an end |
| Control point | A point that pulls the curve toward it. The curve does not pass through it. |
| Pad unit | The unit of place in a drawing. It does not change with the zoom. |
| Ink | What gives a stroke its color: a cell, a color or a lane |
| Brush | What turns the pen points into curves, and lays the ink along them |
| Window | The number of pen points that the brush fits into curves at one time. The default is 12. |
| Palette | Five colors with a name, such as Teacher or All colors |
| Place | The position of a color in its palette, from 0 to 4 |
| Cell | One palette and one place, such as "Teacher, place 2". In the rings above, a cell is also a shape that the finger touches. In this section, it always means the palette and the place. |
| Lane | One of the color positions of the first ring, with Ring. A lane keeps the last color, width and opacity chosen in it. |
| Theme | Light or dark, as the person who reads the drawing has chosen |
| Channel | An optional value at each curve end: pressure, time, altitude or azimuth |
| Tagged part | A piece of the file that starts with a tag and its byte length, so an app can skip it |
| Altitude and azimuth | The tilt of the pen: its angle from the page, and its direction around the point |
| Band | A horizontal slice of the drawing, 2,000 pad units high |
| Box | The smallest rectangle around a stroke |
| Ribbon | The triangles that the GPU draws for one stroke |
| Deflate | A standard method of compression, which browsers can read |

### What is kept

The file keeps what the person saw. While the pen writes, the brush turns its points into
curves, one window of points at a time. A curve finishes as soon as the three points after its
window exist, because they give its end tangent. So the part not yet fitted, behind the
pen, is at most 15 points long. A finished curve never changes. When the pen lifts,
the brush makes the last curves from the points that remain. No step fits that stroke
again, so a drawing stays as its author left it. The raw points of the pen exist only while
the stroke is written.

A later improvement of the fit changes new strokes only. Selection and erasing use
points along the saved curves. An older file that holds raw points is fitted once, when
it loads.

### Size

These numbers come from nine tries of a real topology course: 2,115 strokes and 110,548
points of the pen. The longest proof has 490 strokes and 24,479 points.

| Format | Bytes per pen point | All nine tries | Longest proof |
|---|---|---|---|
| JSON objects of raw points, as lea saves today | 67.2 | 7,256 KiB | 1,321 KiB |
| JSON with curves in base64, pressure and time | 3.3 | 354 KiB | 81 KiB |
| This format, pressure and time | 0.94 | 101 KiB | 22.3 KiB |
| This format, time, no pressure | 0.85 | 91 KiB | 20.2 KiB |
| This format, pressure, no time | 0.74 | 80 KiB | 17.6 KiB |
| **This format, no time, no pressure** | **0.65** | **70 KiB** | **15.3 KiB** |

The same longest proof as an image of 2120 by 2900 pixels:

| Image | Size |
|---|---|
| WebP, quality 60 | 100 KiB |
| WebP, lossless | 133 KiB |
| WebP, quality 90 | 150 KiB |
| PNG | 372 KiB |

The format is about ten times smaller than WebP at quality 90, and it stays sharp at any
zoom. A file of 20 MB would hold about 31 million points of the pen, or about 1,270 proofs
as long as this one.

### The file

The file is binary. Every number is a variable-length integer: seven bits in each byte,
and the top bit says that another byte follows. A signed number is stored in zigzag form,
so a small negative number stays small.

| Part | Content |
|---|---|
| Format number | It changes only for a change that an older app cannot skip |
| Tagged parts | The number of parts, then each part: its tag, its byte length and its bytes |
| Bands | Each band alone, compressed with raw deflate |

| Tag | Part |
|---|---|
| 1 | The table of inks |
| 2 | The table of brushes |
| 3 | The table of widths |
| 4 | The band table. For each band: its number, its lowest point, its stroke count and its byte length |
| 5 | The band boxes. For each band, in the order of the band table: the left, top, right and bottom of its ink, in quarters of a pad unit, rounded outward |

An app skips a part with a tag that it does not know. It can read the band table and
decompress only the bands that it shows. A file from an older pen has no band boxes, and
its format number is the same.

| Field of a stroke | Content |
|---|---|
| Order | The difference from the order number of the stroke before |
| Ink | An index in the table of inks |
| Brush | An index in the table of brushes |
| Width | An index in the table of widths |
| Flags | Straight pieces, paint area, single dot, width that follows the pressure |
| Box | Left, top, width and height, in whole pad units |
| Count | The number of curves |
| Length | The number of bytes of the curves and the channels |
| Curve bytes | The number of bytes of the curves |
| Curves | The start point, and then the curves |
| Channels | The number of channels, then each channel: its id, its byte length and its values |

The order number is also the identity of the stroke. It keeps the time order across
bands, because crossing strokes and watercolor depend on that order. A deleted stroke
leaves a gap: the other numbers do not change.

A curve holds two control points and an end point. Each one is the difference from the
point before it. Coordinates are in quarters of a pad unit, so a point moves by 0.125
unit at most. The fit itself allows more than that.

The curves hold only places. Every other value is a channel. A channel has one value at
the start of the stroke and one at each curve end. The first value is whole, and each next
value is the difference from the one before. There is about one curve for each 11 points of
the pen. A stroke with no channel pays one byte, for the number of channels. An app skips a
channel that it does not know, so it still draws the stroke.

| Id | Channel | Unit | When it exists |
|---|---|---|---|
| 1 | Pressure | Hundredths | The stroke uses pressure |
| 2 | Time | Milliseconds | The app turns it on, for example when a teacher records their voice while annotating a work |
| 3 | Altitude | Hundredths of a radian | A brush asks for tilt |
| 4 | Azimuth | Hundredths of a radian | A brush asks for tilt |

Each channel costs about two bytes on each stroke, before compression, for its id and its
byte length.

- A **paint area** stores its outline as straight points, then its cuts: two points and
  a width each.
- An **erased part** of a stroke leaves separate strokes, each with its own curves.

### Inks

| Ink | Content | On another theme |
|---|---|---|
| Cell | A palette name, a place, and the light and dark colors of that place. The fallback is the light color. A Teacher color uses it. | The reader's theme chooses the light or the dark color |
| Color | One color, such as `#272589ff`. Every other palette and the Compass use it. | Stays the same, so a dark color can disappear on a dark page |
| Lane | The number of a lane, from 0 to 4, and its color when the file was saved. The two theme lanes hold a light and a dark color. Ring uses it, while lanes exist. An older file can hold lane 5: its strokes show their saved color. | The two theme lanes follow the reader's theme. The others stay the same. |

A cell uses the name of the palette, because the order of the palettes can change.

The table of inks holds the colors, so the file alone gives the same drawing on any app and
any version. A later change to a palette changes only new strokes.

Each entry starts with one fallback color. Then a tag and a byte length give its kind and
its own data, and a plain color has no more data. An app that does not know a kind draws the
fallback, so a new kind of ink never hides a stroke.

A color is stored in sRGB as `#RRGGBBAA`, in four bytes. The pen makes its colors in OKLCH
and fits them to sRGB, so eight bits for each channel are enough. On a grid of 51,600 colors
of the pen, this moves a color by 0.0043 at most in Oklab, and by 0.001 on average. Two
colors look different from about 0.02. A wide-gamut color is a new kind of entry: it adds its exact color after its fallback.

### Brushes

A brush has two jobs. It turns the pen points into curves, fitted or not, and it lays the
ink along those curves. A brush that does not fit gives straight pieces, and a flag of the
stroke says so. The file stores only curves and straight pieces, for every brush. A brush
never stores data of its own, and a stroke cannot change its brush later.

A stroke stores the index of its brush in the table of brushes. An entry of the table holds
the id and the version of the brush, such as `pen@1` or `watercolor@1`, and its settings,
such as an opacity of 0.45.

The ink is drawn on canvas, so a brush can do more than a plain line: grain, texture or a
wet edge. The curves do not change, and only the brush reads them. Watercolor is a brush
in this format.

- **Version.** A new look for a brush gets a new version. A stroke keeps the version it was
  drawn with, so what the person saw is what stays.
- **Chance.** A brush that uses chance takes its seed from the order number of the stroke.
  So it draws the same stroke the same way each time.
- **An unknown brush.** An app that does not know a brush draws the stroke with `pen@1`. The
  stroke stays visible.

The brush adds about one byte to each stroke, before compression.

### Bands

A band is 2,000 pad units high and holds the strokes that start in it. Its entry in the band
table gives its lowest point, so the app knows when a stroke from a band above reaches the
view. A long note loads only the bands that it shows.

A band's box holds all its ink, with the width: each line is grown by its widest half
width, as the painter's R-tree grows it, and a paint area keeps its outline. A stroke that
goes down into the next band stays in its own band's box. `File.bandsIn(table, view)`
gives the bands whose box meets the view. A band with no box, from an older pen, counts as
meeting every view. `File.encode(…, ~withBoxes=false)` writes a file as an older pen did. The points of a stroke stay in pen
order, so the order by position applies to strokes, not to points.

A move changes only the start point and the box of a stroke, because every other value is
a difference.

### Painting

The cost of a pen move must not grow with the number of strokes, and a pan, a zoom or a
resize must not paint pixels again. So the GPU draws the ink. Each frame draws the strokes
that meet the view again into one canvas the size of the view, over the page the app gives.

**Each finished stroke is a list of cubic curves,** and the vertex shader cuts each curve
into straight pieces. It counts the pieces on the screen with Wang's formula, so each piece
stays within a quarter pixel of the curve. A zoom changes the count and builds nothing
again, and a straight line is one piece. A curve takes 16 pieces at most: when the pen
fits a curve, the CPU splits it in two until it needs 16 pieces or fewer at zoom 8 on a
screen of pixel ratio 3. A straight line becomes curves with their controls at the thirds,
and a dot is one curve of no length.

**The ribbon follows the curves** at half the width on each side. A half disc at each end
of each curve makes a round cap at each end of the stroke, and a round outer side at each
sharp turn. A half disc is a polygon, so the edge keeps its 4 samples to a pixel. Its count
of sides follows its radius on the screen, within a quarter pixel too. The half width and
the time the pen wrote the ink go from one end of a curve to the other.

**A curve takes 4 texels of a float texture:** its four points, the half width and the
time at each end, how far along its stroke it starts, its length and its stroke. A second
texture gives each stroke its color, its depth, its number and its length. The shader reads
them with `texelFetch`. A draw call gives each curve the same count of vertices in one
triangle strip: as many as the most pieces and the most sides that the zoom and the widest
stroke of the call need. A vertex finds its curve, its place on the curve and its side from
its number. A vertex that its curve does not need lies on the curve's end and draws nothing.
At zoom 1 on an iPad, a curve of a thin line takes 18 vertices; at zoom 8, 44.

**All the finished curves lie in one table,** in the order of the strokes. Translucent ink
needs that order to blend right. A new stroke is always on top, so its curves are added at
the end of the table, and only they are sent to the GPU. A delete, an undo, the end of a
move or a new theme builds the table again.

**A frame draws only the ink that meets the view.** An R-tree holds the box of each stroke,
grown by its widest half width, and the box of each paint area. A new stroke adds its box,
and a new buffer builds the tree again. The painter asks the tree when the view, the size
of the canvas or the strokes change, and keeps the answer until the next change. The
strokes it finds are ranges of the table. Two ranges are drawn in one call when they touch,
or when fewer than 64 curves lie between them: the GPU clips a few out of view faster than
it takes one more call. So the cost of a frame follows the ink in view, not the whole
note.

**A pan or a zoom changes a few uniforms,** and a resize changes the size of the one
canvas. No pixels are kept outside the view. The ink that comes into view is drawn from the
table: no part of it is built again.

**The ink is transparent and stays apart from the page.** Its layer takes
`isolation: isolate`, so a PDF or a score under it keeps its own colors. Each stroke is
laid at its opacity. Watercolor is 45% opaque, so two strokes that cross get deeper.

**The host chooses how the ink meets the page,** with the `mode` of `ScribbleView`. With
`cover`, the default, the ink hides what is under it. With `glaze`, the page shows through:
the whole layer multiplies a light page and screens a dark one, so a color over a PDF's
black print keeps the print black. lea uses `glaze` to highlight a PDF. The mode is the
same for every stroke.

**Each pixel of a stroke is drawn once,** so watercolor stays even where a stroke crosses
itself. Each stroke has a depth, the newest nearest, and the depth test lets one stroke
write a pixel only once. The canvas has 4 samples to a pixel, and each sample is fully in
or fully out, so the edges are smooth and the test stays exact.

**A paint area** is a mesh of triangles, built on the CPU, and drawn behind every line,
through the stencil. A fan of triangles from
the first point of its outline inverts the stencil: the pixels that an odd number of
triangles cover are inside, even where the outline crosses itself. The eraser's cuts clear
the stencil, and one rectangle lays the area's color where the stencil is set.

**While the pen writes,** the live stroke has two small textures of its own, drawn last.
Each curve the pen freezes is written once. The tail of points behind the pen becomes
straight curves, written again at each move, so a move sends only the tail.

**A hit test** asks the R-tree for the strokes near the point, then measures the distance
from the point to each of their curves. A ribbon covers a point within half the width of
one of its curves. A paint area keeps its triangles for the test.

**A selection that moves** keeps its place in the table. The frame draws the other
strokes, then the moving ones whole, on top, at the finger's offset. When the finger lifts,
the strokes take their new place, and the table is built again.

### What other products do

| Product | What it stores |
|---|---|
| [PencilKit](https://developer.apple.com/documentation/pencilkit/pkstrokepoint-swift.struct.md) | Control points with time, size, opacity, force and tilt, in opaque binary |
| [tldraw](https://tldraw.dev/sdk-features/draw-shape) | One start point and small deltas in base64, about [80% smaller](https://tldraw.dev/releases/v4.3.0) than JSON. A shape ends after 600 points. An [R-tree](https://tldraw.dev/sdk-features/performance) finds the shapes in view. |
| [Excalidraw](https://docs.excalidraw.com/docs/codebase/json-schema) | JSON points and an array of pressures |
| [Rnote](https://github.com/flxzt/rnote) | Gzipped JSON |
| [InkML](https://www.w3.org/TR/InkML) | XML traces, a W3C standard |

[Concepts](https://concepts.tophatch.com/en/media) says that its strokes are vectors. It
does not publish its file format or the design of its engine.

<script type="module" src="./lanes.js"></script>
<script type="module" src="./teacher.js"></script>
<script type="module" src="./shaders.js"></script>
