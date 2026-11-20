::: plan Blocks
1. [x] **Numbered lists**
   - [x] Built, checked and committed (`397dfd9`)
2. [x] **Fix: the caret after a task's box**
   - [x] `[] ` and a space put the caret after the box
3. [x] **Blocks: one list of blocks**
   - [x] Agree on the name, the clash rule and the layers
   - [x] `Blocks.t`, `merge` and `shortcuts` in `@epure/editor`
   - [x] `Page.read` and `Clipboard` take `~blocks`
   - [x] `TiliaEditor.Blocks` with rules; `View`, `SectionEditor`, `Sync`, `Port`, `Conflict` read the merged blocks
   - [x] `Markdown.options`, `MarkdownField`, both `index.d.ts`, the dev pages, the demo
   - [x] Every check, then rebuild both packages
   - [x] `EDITOR.md` and `DECISIONS.md`
4. [ ] **minidoc moves to `MinidocBlocks`** waiting
   - [ ] Hand the list of broken calls to minidoc's agent
5. [ ] **Commit** waiting
   - [ ] The caret fix
   - [ ] Blocks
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
