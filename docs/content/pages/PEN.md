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
With nothing selected, drag a line to move its group: the group moves, and
nothing stays selected. Tap the red cross with a
finger or the pen to delete the selection. With nothing selected, a finger that
starts mostly up or down from an empty place scrolls the page, and a quick lift lets it glide on.
A touch stops the glide. The prototype below scrolls this page the same way,
with no glide. The mouse works as the pen.

## Try it

<div class="lanes"></div>

Hold still, touch More twice to reach the settings, then touch **Color**. Its
ring chooses how a color is picked: Ring, Fan or Compass. The Form switch changes Ring and
Fan between smooth and hexagons. The Gaps switch shows the out-of-range values.
Both flip on contact. The chosen ones are white on dark. The bar shows
the settings, and they stay across a reload.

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
| Zone | A rectangle of the drawing that the app must draw again |
| R-tree | An index of boxes. For a zone, it finds the boxes that touch it, and it does not look at every stroke. |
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

The cost of a pen move must not grow with the number of strokes. So the app paints in
layers, from bottom to top:

| Layer | Content | When it changes |
|---|---|---|
| Page | The paper, a PDF or a score. The app gives it. | Never, for the pen |
| Finished canvas | Every finished stroke in the view and in a margin around it | Only in a zone, when strokes change |
| Live group | The stroke under the pen, on two canvases | At each pen move |
| Moving layer | The strokes of a selection that moves | Once, when the move starts |
| SVG | The selection box and the rings | With the gesture |

**The layers of ink are transparent,** so the page shows under them. The finished canvas,
the live group and the moving layer are inside one wrapper. Only the wrapper uses
`mix-blend-mode`: `multiply` on a light page and `screen` on a dark one. So black notes stay
black under watercolor. The browser does one blend for all the ink, and a new line stays
opaque and on top of the older ink.

**While the pen writes,** the live group holds two canvases. One receives each finished
curve once. The other holds the tail, at most 15 points, and it is cleared at each move.
So a move draws only the tail. The group element carries the opacity of the brush, so a
watercolor stroke stays even where it crosses itself. While a watercolor stroke is written,
the group also blends with the ink under it, so it looks the same before and after the lift.

**When the pen lifts,** the app draws the stroke once on the finished canvas and clears the
live group. A new stroke is always on top of the others, so nothing below it redraws.

**When strokes change,** by a delete, an undo or the end of a move, the app redraws a zone:

1. An R-tree holds the box of each stroke, and finds the strokes that touch the zone.
2. The app sorts them by order number.
3. The app clips to the zone, clears it, and draws those strokes again.

**A watercolor stroke** is drawn on a temporary layer the size of its own box inside the
zone. The layer is then laid on the finished canvas at the opacity of the brush, with
`multiply` on a light page and `screen` on a dark one. So two strokes that overlap get
deeper.

**A selection that moves** goes on its own transparent layer, and only that layer moves.
The strokes leave the finished canvas when the move starts, and the app redraws their zone.
When the finger lifts, the strokes return and the app redraws the zone they land on.

**A pan** moves the finished canvas with a CSS transform and paints nothing, so it shows no
blank area. The canvas is 2 times the view on each axis: half of the view is ready on
each side. When the view passes 75% of that margin, the app shifts the pixels back and paints
the new strips. A guard reduces the margin if the canvas would pass 16.7 million pixels, the
limit that iOS has had.
**A zoom** scales the canvas during the gesture, and the app redraws the whole view at the
end. **A change of theme** also redraws the whole view. Each decoded stroke keeps its
`Path2D`, so a redraw does not decode it again.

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
