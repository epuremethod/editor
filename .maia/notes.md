::: plan Selection restyle, table Tab, footnotes and marked code
1. [x] **Pen: a change of the pen restyles the selection** built, not tried on the iPad
   - [x] Ten scenarios in Tray.feature
   - [x] A tap on a color or brush well changes the selected strokes
   - [x] A color from the ring and a width from the tools change them too
   - [x] One undo for each change
2. [x] **Tables: Tab at the end of a row** built, not tried by hand
   - [x] Agree what Tab does at the end of a row
   - [x] Change the scenarios in table.yaml and EDITOR.md
   - [x] Build
3. [x] **Footnotes in the core** built
   - [x] A definition is a form, `[^label]: `
   - [x] Page reads and writes a definition
   - [x] The shortcut makes a definition
4. [x] **Footnotes in the view** built, not tried by hand
   - [x] Number the references in the order of the document
   - [x] Draw a reference and a definition
   - [x] Show a reference's source under the caret
5. [x] **Marked code span** built, not tried by hand
   - [x] The host's blocks name a prefix and a mark
   - [x] Draw `code--mark` and `code--mark-blue`
   - [x] Show the prefix and the word under the caret
   - [x] A code span ends as bold does
6. [x] **Hand over to minidoc**
   - [x] Build tilia and send the field of the blocks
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
