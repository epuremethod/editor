# The sources of the Hershey font

`node written/glyphs.mjs`, from `packages/pen`, reads these files and
writes `src/written/hershey.json`, a line font of Written.

- `HersheySans1.svg`: the letters, with the accents. From the package
  `hersheytext` (Hershey Sans 1-stroke, converted to an SVG font by
  Windell H. Oskay, Evil Mad Scientist).
- `greek.jhf`, `mathlow.jhf`: the Greek letters and the signs of math.
  From github.com/kamalmostafa/hershey-fonts.

The Hershey Fonts may be used by anyone for any purpose, with these
acknowledgements:

- The Hershey Fonts were originally created by Dr. A. V. Hershey while
  working at the U. S. National Bureau of Standards.
- The format of the Font data in this distribution was originally created
  by James Hurt, Cognition, Inc., 900 Technology Park Drive, Billerica,
  MA 01821 (mit-eddie!ci-dandelion!hurt).
