::: plan Pen fixes for lea
1. [x] **Palette stuck on the left**
   - [x] Scenario in Tray.feature
   - [x] Read the window size at the drag start and when the page shows again
2. [x] **Eraser**
   - [x] Scenarios in Tray.feature
   - [x] Lea stops reloading the pen while it erases
   - [x] A hold on the eraser sets its width
   - [x] PEN.md says the hold
3. [/] **Written in the pen**
   - [x] Written.feature, 23 scenarios
   - [x] Move Written to src/written as Pen.Written
   - [x] The host gives the font: Hershey (line) or Latin Modern (fill)
   - [x] One command makes each font file
   - [x] Written lab page on the site
   - [x] Lea uses Pen.Written
   - [x] Smooth Hershey: curves through its points, sharp corners kept
   - [x] Anna checks the glyphs and the rendering in the lab
   - [ ] Ribbon.holding: three equal points hold every point
4. [/] **Draw only the visible ink** the cost is in lea
   - [x] Bring back Rtree.res for strokes and paint areas
   - [x] Query on a change of the view or the strokes
   - [x] Join the ranges next to each other into one call
   - [x] Skip the paint areas out of view
   - [x] Pen meter with ×2 and /2 on the dev page
   - [x] Anna measures the pen alone on the iPad: 60 fps up to ×256
   - [x] Toggle to the old pen on the dev page, to compare
   - [x] Anna compares old and new on the iPad: both 60 fps
   - [ ] lea-d1 finds lea's cost that grows with the ink
   - [ ] ×512 resets the page during the copy
   - [ ] Remove the old painter from the playground before the commit
5. [/] **Curves on the GPU**
   - [x] Curve.res: the point, pieces by Wang, length, along
   - [x] The CPU splits a long curve: 16 pieces at most at zoom 8
   - [x] Curves in a float texture, one drawArrays for each range
   - [x] Half discs for the joins and the caps
   - [x] Hit tests on the curves
   - [x] The live stroke writes again only its tail
   - [x] The join gap becomes 64 curves
   - [x] Scenarios for the live tail and the split, in the fixture
   - [x] Bind them, and each fails on its break
   - [ ] Ink shows over a PDF backdrop on the iPad
   - [ ] Lab: a circle at zoom 8
6. [/] **Band boxes in the file**
   - [x] Tagged part 5 with the box of each band
   - [x] File.bandsIn gives the bands that meet a view
   - [ ] A scenario for File.bandsIn
7. [/] **Ring order: hue, lightness, strength** try it on the iPad
   - [x] Tray.feature scenarios follow the new order
   - [x] Rings.nextParam goes H, L, C
   - [x] PEN.md says the new order
   - [ ] Anna tries the palette
8. [/] **Line of a width above the pen** try it on the iPad
   - [x] 5 scenarios in Tray.feature
   - [x] Tray.lineBox: above the pen, follows it, side away from the hand with no room above
   - [x] The eraser's hold uses the same box
   - [x] PEN.md says it
   - [ ] Anna tries wider, thinner, more, less and the eraser's hold
9. [/] **Render fixtures: Mark and Footnote** waiting
   - [x] Mark.yaml, 15 scenarios
   - [x] Footnote.yaml, 9 scenarios
   - [x] Minimal technical approach in SESSION.md
   - [ ] render/steps.res binds "a drawn page"
   - [ ] The caret through the model, with U+E000
   - [ ] Checks: draws, shows, writes
   - [ ] The render transform and its cards on the Operations page
   - [ ] A "Marked code" section on the Operations page
   - [ ] Remove Mark.feature, Footnote.feature and their steps
10. [/] **Sort the .feature files** waiting
   - [x] Triage in SESSION.md: move, split, stay
   - [ ] Split Block: the drawing with a tag key
   - [ ] Split Rule: drop the repeats of rule.yaml
   - [ ] Split Callout: the × with a removes key
   - [ ] Split Markdown: two drawing scenarios
   - [ ] Code: later, with a highlight key
:::

# Todo
- A click in white space (decided 2026-11-16, note 89): a click under the last block makes empty paragraphs down to the click, with the caret in the last one. The file keeps the empty lines. A session of its own.
- Inline reader: keep an unclosed mark as text. `Inline.read` panics on markdown it did not write: an underscore inside a word (`snake_case`), a bracket with no link after it (`[x]`), an unclosed backtick, a trailing backslash. Paste goes through the same reader.
- CommonMark keeps an underscore inside a word as text, and an unmatched mark as text. The editor's own writer escapes them, so only text written elsewhere fails: by hand, by Claude, or pasted.
- Until then, maia escapes such a line before the editor reads it (see `readable` in maia's `Notebook.res`), and the file keeps the escaped line.
# NEXT
Fix:
- Put opacity in top strong hexagon position (currently empty). Remove from line width.
- [ ] Rings always show with the center of the circle down from pen position.
# Plan
- [x] Close the atoms session.
- [x] Session 1: follow radif's compound kinds; rules parse with the app's function, and the placement is a JSON object the view owns.
- [x] Session 2: the markdown parser: the reader reads like CommonMark and never panics, and the writer escapes only what would pair.
- [x] Session 3: auto-format: shortcuts, markdown's and a client's own, in an ordered list.
- [ ] Later: links by Cmd+K, and $…$ and $$ for math atoms.
