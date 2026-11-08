# Pen

This page proposes how the pen chooses its color and its width. Each
proposal below is a prototype: try it with the mouse, a finger or the pen.
Nothing here is built in `@epure/pen` yet.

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

A lane keeps the last color chosen in it. So the color you made is one
short move away the next time.

In global mode, the text color and the accent follow the theme, and their
lanes have no deeper level. The four other colors are free. In local mode,
all six colors are free.

A right hand reaches the left side of a ring best, and the right side
worst. So the first colors take the strong side, with the first one directly
left. The width takes the weak spot, directly right, because it needs no
aim: touch it, then move up or down. A left hand mirrors the rings.

Touch More, and the next ring opens at once, just ahead of the finger. Every ring
after the first is a center hexagon with up to six glued neighbors. More is
always at the lower right, and a ring with no More leaves that place empty. The
tools have the pen at the lower left, paint and the eraser beside it, undo at
the top and redo at the upper right. The More of that ring opens the settings:
Color at the lower left, the Global switch at the upper left, the Hand switch at
the top and the Theme switch at the bottom. The Theme switch changes the background
between light and dark, and the text color follows it. A touch on a switch flips it at once, with no lift. Every ring mirrors
for a left hand. The settings have no More: lift in the middle to leave them.

Paint is a filled stroke. Draw the outline of an area, and the area fills
with the color, behind every line. The outline closes itself. The eraser
cuts the area as it cuts a line.

The width works the same in every proposal. Touch its cell to enter it,
then move up
for a wider line and down for a thinner one. Each 36 px doubles or halves
the width, up to 200. The width shows in black on
white in the top corner away from the hand: top left for a right hand, top
right for a left hand. The color preview stays on that side too.

The eraser uses the width. Choose it, then drag: it cuts every line it
crosses and removes the ink under it. A color brings the pen back.

The pen draws, and a finger never draws. Tap a line with a finger to select
it and the lines near it. Drag a line to move it. Tap the red cross to delete
the selection. Tap an empty place to clear it. A finger held still still
opens the first ring. The mouse works as the pen.

## Global and local

The pen has two modes. The Global hexagon in the settings ring switches them.
The hexagon is black when global is on, and white when it is off.

- **Global.** A stroke keeps its lane, not its color. A new color in a lane
  recolors every stroke of that lane, past and future. One width serves
  every stroke, past and future. A drawing stays in one palette.
- **Local.** A stroke keeps the color and the width it was drawn with. A
  new color or width serves only the strokes after it.

In both modes the lanes are the same, and each keeps its last color.

## Try it

<div class="lanes"></div>

Hold still, touch More twice to reach the settings, then touch **Color**. Its
ring chooses how a color is picked: Ring, Fan or Compass. The Form switch changes Ring and
Fan between smooth and hexagons. The Gaps switch shows the out-of-range values.
Both flip on contact. The chosen ones are white on dark. The bar shows
the settings, and they stay across a reload.

A swatch and a short line of ink show the color the lift gives. They stay in
one place, on the side away from the hand. Lift close to the point where you
entered, and the lane keeps its color. The colors are in OKLCH. When a color
does not fit the screen, its strength goes down until it fits, unless Gaps
is on.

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

Compass has no lanes, so a stroke drawn under Compass keeps its own color. The
Global switch does not recolor it.

Two strokes give 42 fixed colors. Further strokes reach the colors between
them, and a path always gives the same color.

## Palettes

Compass will have 36 palettes in six families. A palette has five colors and a
symbol. The symbol helps a person who cannot see the color. Compass uses them in
its first ring.

The colors come from `docs/scripts/palette-search.mjs`. Each palette has a goal: bands
of hue, a range of lightness and a range of strength. The search keeps its five colors
as far apart as it can. The Teacher palette is fixed: its colors stay apart under
simulated color blindness, with a contrast of about 3:1. It has one row of colors
for the light theme, and one for the dark theme. A Teacher stroke remembers its cell,
so a drawing follows the theme. The Watercolor family draws at 45% opacity, and two
strokes that overlap get deeper.

Each palette except Teacher shows a reference: a work by a strong colorist of that
subject. Each work links to its page. The works are in the public domain or under CC0, except
the two by Bridget Riley, which are under copyright and shown here in homage. The colors of a palette do not come from its work yet.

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

<script type="module" src="./lanes.js"></script>
