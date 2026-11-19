::: plan Tray fixes
1. [x] **All colors**
   - [x] A hold always opens the six start colors
2. [x] **Rings**
   - [x] An inward crossing keeps the circle on the same side
   - [x] The center moves 56 px, the width of the band
   - [x] The right of the path still raises the value
3. [x] **Tray state**
   - [x] A reload keeps the tray hidden or shown (pen and lea)
4. [x] **Six hexagons of tools**
   - [x] Fixture: wider 12, more 2, pressure 4, thinner 6, less 8, clear 10
   - [x] Width and opacity by distance from the entry
   - [x] Pressure as one toggle
   - [x] Settings at 4 on wet paper: pressure and drop
   - [x] Signs of the new hexagons
   - [x] Pen page, proc and lea rebuilt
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
