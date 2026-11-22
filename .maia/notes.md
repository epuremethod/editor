::: plan Pen
1. [/] **Cut the latency**
   - [x] Prediction tried and removed: a stable line is better
   - [x] One read of the surface's place for each pointer event
   - [ ] Try Safari at 120 Hz with the probe
2. [x] **The ring of a well**
   - [x] Scenarios in Tray.feature
   - [x] The well shows the color under the pen before the lift
   - [x] A well with no color opens on a middle green
   - [x] The center dot always shows; the hue changes from the first move
   - [x] Center 36 px, band 56 px, outer edge 92 px
   - [x] A lift within 6 px of the touch is a tap
   - [x] Strength as a share of the strongest: blue reaches a bright cyan
   - [x] Tried on the iPad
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
