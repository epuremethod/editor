::: plan Corner resize
1. [/] **Resize a selection from its corner** committed; try on the iPad
   - [x] Scenarios in Gestures.feature
   - [x] Steps for the width
   - [x] One shift from the drag: offset, anchor, scale
   - [x] A Sizing hand from the top left corner, k held at 0.05 or more
   - [x] The GPU scales the selection while the finger drags
   - [x] The drop scales points, curves and cuts, and snaps each width
   - [x] A handle on the frame
   - [ ] Try it on the iPad: the shaders are not tested on a GPU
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
