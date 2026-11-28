::: plan Pen fixes for lea
1. [x] **Palette stuck on the left**
   - [x] Scenario in Tray.feature
   - [x] Read the window size at the drag start and when the page shows again
2. [x] **Eraser**
   - [x] Scenarios in Tray.feature
   - [x] Lea stops reloading the pen while it erases
   - [x] A hold on the eraser sets its width
   - [x] PEN.md says the hold
3. [/] **Written in the pen** check the lab
   - [x] Written.feature, 23 scenarios
   - [x] Move Written to src/written as Pen.Written
   - [x] The host gives the font: Hershey (line) or Latin Modern (fill)
   - [x] One command makes each font file
   - [x] Written lab page on the site
   - [x] Lea uses Pen.Written
   - [x] Smooth Hershey: curves through its points, sharp corners kept
   - [ ] Anna checks the glyphs and the rendering in the lab
   - [ ] Ribbon.holding: three equal points hold every point
4. [/] **Ring order: hue, lightness, strength** try it on the iPad
   - [x] Tray.feature scenarios follow the new order
   - [x] Rings.nextParam goes H, L, C
   - [x] PEN.md says the new order
   - [ ] Anna tries the palette
:::

# Todo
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
