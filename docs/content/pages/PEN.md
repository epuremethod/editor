# Pen

This page proposes how the pen chooses its color and its width. Each
proposal below is a prototype: try it with the mouse, a finger or the pen.
The inputs are built in `@epure/pen`.

## Demo

This is `@epure/pen` itself, with every input, palette and brush. Press the pen and hold it
still to open the rings. A finger does not open them, because it is not precise enough to
choose a color. The mouse counts as the pen. On the width cell, a vertical move sets the width and a horizontal
move sets the transparency, each after 12 px. The drawing saves itself in this browser. The bar
shows the size of its file.

[**Open the demo**](./pen-demo/index.html) on a page of its own, or use it here.

<iframe class="lab-frame" src="./pen-demo/index.html" title="pen demo" loading="lazy"></iframe>

## Lanes

Hold one finger still for a third of a second. A ring opens around it, with
no gap. Six colors are glued around the center on the strong side. The width
is directly right, and More is just below it. Move into a lane and lift to
choose it. Move through a lane and on, and a deeper level opens from the
point where you entered it. The lift chooses what the finger reached.
Lift in the middle, and nothing changes.

A path of the hand is always the same choice, so the hand learns it, as it
learns a letter. After a few days you choose without looking. The red line
in each prototype is that path: a branch of the tree you drew.

A lane keeps the last color, width and opacity chosen in it. So the pen you
made is one short move away the next time. The first time you choose a lane,
it takes the width and the opacity you have.

All six colors are free. The text color and the accent start with the colors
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
Color at the lower left, the Hand switch at
the top and the Theme switch at the bottom. The Theme switch changes the background
between light and dark, and the text color follows it. A touch on a switch flips it at once, with no lift. Every ring mirrors
for a left hand. The settings have no More: lift in the middle to leave them.

Paint is a filled stroke. Draw the outline of an area, and the area fills
with the color, behind every line. The outline closes itself. The eraser
cuts the area as it cuts a line.

The width works the same in every proposal. Touch its cell to enter it,
then move up
for a wider line and down for a thinner one. Each 36 px doubles or halves
the width, in four steps, up to 192. The pen's path shows as a line in the
current color, at the width and the opacity it is choosing, and the lift erases
it. The width shows in black on
white in the top corner away from the hand: top left for a right hand, top
right for a left hand. The color preview stays on that side too.

The eraser has a width of its own, 12 at first. Choose it, then drag: it cuts every line it
crosses and removes the ink under it. While the eraser is chosen, the width cell sets
its width. A color brings the pen back.

The pen draws, and a finger never draws. Circle lines with a finger, from an
empty place: the finger paints an area over the ink, and the lift selects what
it circled and shows the box and the red cross. Start the circle sideways. A
tap selects nothing, and clears the selection. While something is selected,
any drag moves the selection, wherever it starts; tap first to select again.
A touch never selects a line: only a loop selects. Tap the red cross with a
finger or the pen to delete the selection. With nothing selected, a finger that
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
| `point(i)`, `u_pointCount` | the points the pen wrote on this page, in order: x, y, time, stroke |
| `pointAt(t)` | the last point written at or before the time `t` |
| `stroke(seed)` | a stroke's length, and the times of its first and last points |
| `screenOf(at)` | a point of the pad on the screen, in CSS pixels |
| `hash`, `noise`, `fbm` | noise |

### How the pen draws them

Each vertex keeps how far along its stroke it lies, the stroke's number, the
time the pen wrote it and the stroke's normal: 52 bytes instead of 32. Only a
stroke the pen writes on this page keeps its times. A stroke from before has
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
- 20 more bytes for each vertex, always.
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

## Try it

<div class="lanes"></div>

Hold still, touch More twice to reach the settings, then touch **Color**. Its
ring chooses how a color is picked: Ring, Fan or Compass. The Form switch changes Ring and
Fan between smooth and hexagons. The Gaps switch shows the out-of-range values.
Both flip on contact. The chosen ones are white on dark. The bar shows
the settings, and they stay across a reload. So do the lane, the Compass
color and the tool: a reload ends only the eraser.

A swatch and a short line of ink show the color the lift gives, with the
width and the opacity of its lane. They stay in
one place, on the side away from the hand. Lift close to the point where you
entered, and the lane keeps its color. The colors are in OKLCH. When a color
does not fit the screen, its strength goes down until it fits, unless Gaps
is on.

## Width

The width cell steps through a table of widths, from 0.0625 up to 192. Each
octave holds four equal steps, so a step grows with the width: 0.125 from 0.5,
0.25 from 1, 0.5 from 2, and on. The pen moves 9 px for one step, after 12 px
that change nothing, and 36 px doubles the width. Up is wider and down is
thinner.

The scale shows every width, the thinnest at the bottom. On the left is the
distance the pen moves up from the thinnest. The distance is drawn at twice its
length, so a label fits beside each step. Each bar is as long as its width, at
100% zoom.

<div class="widths"></div>

## Ring and Fan: forking

A color has three values: its hue, its strength and its lightness. A flat
field shows only two of them at once. So Ring and Fan fork without end: hue,
then strength, then lightness, then hue again. Each selector changes one value
and starts from the color the last one gave.

**Ring.** The angle where the finger crosses a ring picks the value. A straight
line keeps the hue, then the strength, then the lightness: it changes nothing.
To change the hue, bend sideways in the first ring, then go on out. Go back
into a ring to change it again. A full circle shows every value twice, and
its two ends meet with no jump.

**Fan.** The farther the finger goes from the point of a fan, the more the
value changes, and a fan always shows every value. A sharp turn keeps the
value and opens the next fan from the corner. A turn to the left lowers the
next value; a turn to the right raises it. Near its point, a fan has a safe
zone where the value does not change, so a turn there keeps it. Go back into
the fan before, and the new fan closes.

**Gaps.** With the Gaps switch on, Ring and Fan keep the strength of a color
while the hue or the lightness moves. A value that does not fit the screen shows
as a dark gap. A finger in a gap gets the nearest value that fits. A strong
color has a large gap, so lower its strength first to reach more hues.

## Compass: muscle memory

Ring and Fan start from the color you have, so the same move gives a different
color each time. The hand cannot learn it. In Compass, each color has one
fixed path, from every color.

Under Compass, the first ring changes. Five colors of the current palette, glued
together, take the strong side around the center. The Palette cell is at the upper
right, the width is directly right, and More is just below it. A left hand mirrors
the ring. The center shows the color you have. Lift in the center to keep it.

Each Teacher color keeps the width and the opacity chosen with it, as a lane
does. A thin orange for corrections and a wide, faint green for a highlight
stay one move apart. The other palettes change their color on every path, so
they share the width you have.

A touch on the Palette cell opens six families. A stroke into a family opens its six
palettes, and a stroke into a palette shows its five colors. Lift on a color to choose
the palette and the color. Lift in the center to choose the palette and keep the ink.
The next hold shows the five colors of the chosen palette.

A palette of the Watercolor family draws at 45% opacity. A stroke stays even where it
crosses itself, and two strokes that overlap get deeper. A Teacher stroke remembers
its cell, so it changes with the theme.

The first stroke goes into a color. Lift after it for the plain color. Past 23 px,
seven hexagons open on that hue, glued together. A stroke goes from the center
of a group to a neighbor, and the next group opens on that neighbor. The lift
gives the hexagon under the finger.

Each stroke after the hue moves one value. Up is lighter and down is darker.
Upper right is stronger and lower left is weaker. Lower right turns the hue
clockwise and upper left turns it back. A stroke back is a stroke like the
others: it takes the color shown behind and opens a new group.

The size of each stroke comes from a search. The first stroke moves far, and each
next stroke moves less, down to about one visible step at the fifth stroke. Then
each stroke moves half as far. A path always gives the same color. Five strokes
reach 98% of the gamut.

Two strokes give 42 fixed colors. Further strokes reach the colors between
them, and a path always gives the same color.

## Palettes

Compass will have 36 palettes in six families. A palette has five colors and a
symbol. The symbol helps a person who cannot see the color. Compass uses them in
its first ring.

The colors come from `docs/scripts/palette-extract.mjs`. The script reads the reference
work of each palette and groups its pixels by color. A second pass groups only the vivid
pixels, so a small bright area can count. The script then keeps the five groups that are
far apart and strong in the work. All colors keeps the first ring from the search above.
The Teacher palette is fixed. Counter-clockwise from 12 o'clock, it holds the text
color, the theme's accent as a contrast color, an orange, a purple and a green. The
contrast color sits at 10 o'clock, next to the text color. The orange stands for the
teacher's red. The text color changes with the theme, and the other four stay the
same. The orange, the purple and the green stay apart for a reader with protanopia,
deuteranopia or tritanopia. They are lighter than text: on white, their contrast is
between 2.7:1 and 3.5:1. An app can give each Teacher color with `--pen-teach-main`,
`--pen-teach-contrast`, `--pen-teach-orange`, `--pen-teach-purple` and
`--pen-teach-green`, and Teacher then draws with them. A stroke keeps its stored
colors for a page that gives none. A Teacher stroke remembers its cell,
so a drawing follows the theme of the person who reads it. Under Teacher, the first ring is the whole choice: a stroke past a color opens no next group. The Watercolor family draws at 45% opacity, and two
strokes that overlap get deeper.

<div class="teacher-picker"></div>

Each palette except Teacher shows a reference: a work by a strong colorist of that
subject. Each work links to its page. The works are in the public domain or under CC0, except
the two by Bridget Riley, which are under copyright and shown here in homage.

Each card shows the first ring of its palette, then the group that the second stroke
opens on each of its five colors. Click a card to see its work large, the details of
its colors and the link to its source. The arrows and the arrow keys show the
palette before and the palette after.

<div class="palettes"></div>

## Compass: what the search found

The first ring and the size of each stroke come from a search, not from a guess.
The script is `docs/scripts/compass-search.mjs`. It runs on every core, and it uses
the same measure as the maps below:

```
node docs/scripts/compass-search.mjs [seconds] [seed] [grey|free] [workers]
```

The search chooses the lightness, strength and hue step of each of the five strokes
after a cell, and the hue, lightness and strength of the cells of the first ring.
Each stroke moves at most as far as the stroke before. The score adds three things:
the coverage at each stroke, with more weight on early strokes; the share of fine
colors at five strokes; and how close the paths get to 24 saturated colors and to 8
greys, from black to white. The weights of the score are a choice, not a result.

| Search | Coverage, 3 strokes | Coverage, 5 strokes | Saturated, 1 stroke | Saturated, 3 strokes | Greys, 3 strokes | Colors, 5 strokes | Score |
|---|---|---|---|---|---|---|---|
| Hand-picked ring, searched steps | 54% | 96% | 54% | 84% | 93% | 7,461 | 1.385 |
| One grey cell kept, five hues searched | 60% | 98% | 65% | 85% | 94% | 7,568 | 1.443 |
| No grey cell, no limit on the hues | 64% | 98% | 69% | 87% | 97% | 7,610 | 1.476 |
| No grey cell, hues 45° apart, seed 1 | 57% | 98% | 68% | 89% | 99% | 7,598 | 1.465 |
| **No grey cell, hues 45° apart, seed 2 (Compass)** | **62%** | **98%** | **66%** | **89%** | **97%** | **7,669** | **1.474** |
| No grey cell, hues 45° apart, seed 3 | 60% | 97% | 66% | 86% | 99% | 7,476 | 1.456 |

Without a limit, the search put two greens and two pinks in the first ring. The limit
of 45° between hues keeps six different colors, and it costs almost nothing. All three
seeds found the same shape of ring.

The first ring of Compass:

| Cell | Place | Lightness | Strength | Hue |
|---|---|---|---|---|
| Red | top | 0.64 | 0.22 | 12° |
| Dark olive | upper right | 0.45 | 0.07 | 77° |
| Bright green | bottom | 0.89 | 0.22 | 139° |
| Light teal | lower left | 0.78 | 0.11 | 199° |
| Blue | left | 0.50 | 0.28 | 266° |
| Pink | upper left | 0.56 | 0.24 | 316° |

The steps of Compass:

| Stroke | Lightness | Strength | Hue |
|---|---|---|---|
| 1 | 0.223 | 0.126 | 45° |
| 2 | 0.101 | 0.087 | 32° |
| 3 | 0.061 | 0.064 | 21° |
| 4 | 0.035 | 0.049 | 7° |
| 5 | 0.019 | 0.023 | 4° |

The ratio between two strokes is not constant, so neither one half nor 0.618 is the
best value.

The first ring now has five colors and the Palette cell. The All colors palette comes
from the same search with five cells: seed 1 of three, with the steps above, reaches 55%
of the gamut in three strokes and 97% in five.

**Black, grey and white.** Compass has no grey cell. The table gives the distance in
Oklab to each color after one, two and three strokes; 0.02 is one visible step. The
lightness stays between 0.12 and 0.98, so pure black and pure white are out of reach.

| Color | Hand-picked ring with a grey cell | Compass |
|---|---|---|
| Black (L 0.12) | 0.256, 0.114, 0.053 | 0.115, 0.028, 0.004 |
| Middle grey (L 0.50) | 0.097, 0.018, 0.018 | 0.052, 0.004, 0.001 |
| Light grey (L 0.92) | 0.045, 0.036, 0.001 | 0.066, 0.033, 0.001 |
| White (L 0.98) | 0.044, 0.000, 0.000 | 0.026, 0.000, 0.000 |

**Limits.** The second cell is a dull dark olive in all three seeds, and the first ring
has no bright yellow or orange. A cyan such as `oklch(0.7 0.12 206)` is 0.079 away after
one stroke, 0.029 after two and 0.003 after five. The hand-picked ring was 0.035, 0.035
and 0.004. Numbers cannot say how a ring feels: this ring needs a test on the iPad.

## Compass: rules for the six colors

The first stroke chooses from the six colors of the first ring. From the second stroke, a rule makes
the six colors from the color in the center of the group.

This section compares eight rules from the same first ring. Searched steps is the
rule of Compass.
The page starts on green, where small changes are easiest to see. Choose another
hue with the buttons. Each row is a path of
five strokes. Each group shows the colors that the rule offers, with the chosen
cell outlined. The text under a group gives the lightness, the strength and the
hue of its center. The last hexagon is the color at the end of the path.

Under the paths, each rule has one gamut map for each number of strokes. A map
starts from the first ring, and it holds every color that a lift can stop on.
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
| Palette | Five colors with a name, such as Teacher or Sea |
| Family | A group of six palettes, such as Nature |
| Place | The position of a color in its palette, from 0 to 4 |
| Cell | One palette and one place, such as "Teacher, place 2". In the rings above, a cell is also a shape that the finger touches. In this section, it always means the palette and the place. |
| Lane | One of the six color positions of the first ring, with Ring and Fan. A lane keeps the last color, width and opacity chosen in it. |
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

An app skips a part with a tag that it does not know. It can read the band table and
decompress only the bands that it shows.

| Field of a stroke | Content |
|---|---|
| Order | The difference from the order number of the stroke before |
| Ink | An index in the table of inks |
| Brush | An index in the table of brushes |
| Width | An index in the table of widths |
| Flags | Straight pieces, paint area, single dot |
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
| Lane | The number of a lane, from 0 to 5, and its color when the file was saved. The two theme lanes hold a light and a dark color. Ring and Fan use it, while lanes exist. | The two theme lanes follow the reader's theme. The others stay the same. |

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
view. A long note loads only the bands that it shows. The points of a stroke stay in pen
order, so the order by position applies to strokes, not to points.

A move changes only the start point and the box of a stroke, because every other value is
a difference.

### Painting

The cost of a pen move must not grow with the number of strokes, and a pan, a zoom or a
resize must not paint pixels again. So the GPU draws the ink. Each frame draws every stroke
again into one canvas the size of the view, over the page the app gives.

**Each finished stroke is a ribbon of triangles,** built once. The ribbon follows the
fitted line at half the width on each side. Each end has a round cap, and each sharp turn
is round on its outer side. A curve is cut into straight pieces until each piece is within
0.02 pad units of it, so the line stays smooth at the largest zoom. A vertex keeps its point
on the line and a direction, and the GPU puts it at half the width along that direction.

**All the finished lines lie in one buffer** and draw in one call. A new stroke is always on
top, so its triangles are added at the end of the buffer. A delete, an undo, the end of a
move or a new theme builds the buffer again: for 2,000 strokes, this takes about 20 ms.

**A pan or a zoom changes one matrix,** and a resize changes the size of the one canvas. No
pixels are kept outside the view, and no part of the drawing is painted again.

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

**A paint area** is drawn behind every line, through the stencil. A fan of triangles from
the first point of its outline inverts the stencil: the pixels that an odd number of
triangles cover are inside, even where the outline crosses itself. The eraser's cuts clear
the stencil, and one rectangle lays the area's color where the stencil is set.

**While the pen writes,** the live stroke has a small buffer of its own, drawn last. Each
curve the pen freezes is added once. The tail of points behind the pen is built again at
each move, so a move costs only the tail.

**A selection that moves** keeps its place in the buffer. The frame draws the other
strokes, then the moving ones on top, at the finger's offset. When the finger lifts, the
strokes take their new place, and the buffer is built again.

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
