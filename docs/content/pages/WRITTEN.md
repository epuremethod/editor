# Written lab

`Pen.Written` writes a text in ink. A markdown text with formulas becomes
strokes of the pen, in lines of a given width. A formula between two pairs
of dollars takes a line of its own, at the centre. The strokes have the
time 0, so a host can tell them from the person's strokes.

The host gives the font. A font is a file that one command makes once from
the font's sources. The pen gives two fonts.

| Font | Kind | What the pen draws |
| --- | --- | --- |
| Hershey | line | Each sign as lines, as a hand writes it. MathJax places and sizes a formula's signs, and Hershey draws them. A letter of a formula is slanted. A bar is one straight stroke. |
| Latin Modern | fill | Each sign as one paint area, filled as the paint brush fills it. A formula's signs and bars are MathJax's own paths. |

[**Open the written lab**](./lab/written.html) on a page of its own, or use
it here:

<iframe class="lab-frame" src="./lab/written.html" title="written lab" loading="lazy"></iframe>

## What the lab shows

- **font** switches between Hershey and Latin Modern.
- **text** writes the text area with the pen itself, in a pad. The sliders
  set the width and the height of a capital. The dashed lines show the
  width.
- **glyphs** draws every sign of the font, with its character and its code.
  **points** shows the points of each sign: the font's points over its
  curves, or the points of the outline that Written makes at the height
  28. A last row draws the signs of a formula, as Written draws them.

## How a line is smoothed

A line of Hershey is a few points joined by straight pieces. Written draws
a curve through them instead: a centripetal Catmull-Rom curve, told as the
pen's cubic curves. The curve goes through every point of the font. It
does not loop or overshoot where the points are unevenly spaced.

A point where the line turns more than 60° is a corner. The curve stops
there and starts again, so the corner stays sharp. Hershey turns less than
50° along its curves. A line of two points stays straight.

## How a sign is filled

The pen fills a paint area with a stencil: a fan of triangles from the
first point of its outline, and the pixels that an odd number of triangles
hold. A letter as "o" has two contours. Written puts them in one outline:
each contour is closed, and the step from the first contour to the next
goes out and back. A ray crosses the two halves of a step together, so they
cancel, and the hole stays empty.

A paint area draws no line around it. So the steps between the contours do
not show.

## Using it

```rescript
// The host writes a statement in Latin Modern, 18 high, 560 wide.
switch Pen.Written.writes(statement, ~font=Pen.LatinModern.font, ~size=18., ~width=560.) {
| Ok((strokes, height)) => pad.loads(strokes)
| Error(reason) => Console.log(reason)
}
```

- `Pen.Hershey.font` and `Pen.LatinModern.font` are the two fonts. Each
  one is a JSON file: a pad loads only the font that it imports.
- A pad that does not import `Pen.Written` does not load MathJax.
  `mathjax-full` is an optional peer dependency of `@epure/pen`.
- `node written/glyphs.mjs` makes the two fonts again. With `--otf`,
  `--name` and `--out`, it makes a fill font from any OpenType font.
- A sign that the font lacks is refused with its name, for example: "The
  sign ☃ (U+2603) has no drawing: write it another way."

Latin Modern is under the GUST Font License. Its files and notice are in
`packages/pen/written/latin-modern/`. The Hershey fonts and their notice
are in `packages/pen/written/hershey/`.
