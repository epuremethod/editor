::: plan Link card and pen selection
1. [x] **Link card in the editor** green
   - [x] Remove ⌘-click and its hint
   - [x] A card under a link with the caret: Open, Edit, Remove
   - [x] onFollow for the host
   - [x] Escape and a caret that leaves close the card
2. [/] **Link card in minidoc** waits for your "you can build" in minidoc
   - [x] Brief for minidoc-2d
   - [ ] onFollow and the card's look in minidoc
3. [/] **Pen: change the selected strokes** built, try on the iPad
   - [x] Redraw the selected strokes while the pen moves
   - [x] Keep the pen's own color and width
   - [x] Give the pen's width back after unselect
   - [x] Show the width at the page's zoom
   - [ ] Anna tries it on the iPad (label v2)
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
