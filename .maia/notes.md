::: plan Literate testing
1. [x] **Shift-Enter new line** done
   - [x] Scenarios in break.yaml and Page.yaml
   - [x] Shift-Enter writes a new line in a paragraph or an item
   - [x] The reader and the writer of the file
   - [x] The view draws the new line
   - [x] Docs: notation, EDITOR, DECISIONS
   - [x] Paste keeps a new line
2. [x] **Grip in the margin** done
   - [x] A margin strip picks the block level with the mouse
3. [/] **Render shape for drawn text** intention
   - [ ] Add a render shape to the YAML notation: host marks, page, acts, draws, shows, writes
   - [ ] Show render cards on the docs
   - [ ] Move Mark.feature to YAML, with the ! rule
   - [ ] Move Footnote.feature to YAML
   - [ ] Move the drawing of Rule.feature to YAML
4. [ ] **Docs for the storage YAML**
   - [ ] Show storage/Merge.yaml on the docs
   - [ ] Show storage/Storage.yaml on the docs
   - [ ] Show storage/Identity.yaml on the docs
5. [ ] **Merge of an atom**
   - [ ] Move tilia Merge.feature to YAML as a three-version table
6. [ ] **Split the tilia features**
   - [ ] Callout: the × removal goes to callout.yaml
   - [ ] Cells: the Alt drag goes to cells.yaml
   - [ ] Frontmatter: the format rules go to storage/Frontmatter.yaml
   - [ ] Markdown: the byte rules go to storage/Page.yaml
7. [ ] **Pen notation**
   - [ ] Add a stroke notation and an SVG renderer for the docs
   - [ ] Move Ink.feature to YAML
   - [ ] Painting: the geometry goes to YAML
8. [ ] **Pen rules**
   - [ ] Tray: the tap rules go to YAML (well and pen in, pen out)
   - [ ] Add a gesture notation
   - [ ] Gestures: the touch rules go to YAML
   - [ ] Board: the paint mixing goes to YAML
9. [ ] **Keep as code tests**
   - [ ] tilia: Sync, Block, Blocks, Code, Section, Atoms, Conflict, Links
   - [ ] editor: Typed.feature, storage/Changes.yaml, storage/Blocks.yaml
   - [ ] radif: Images, Uses, Conflict
   - [ ] Write the rule for literate testing in CONTRIBUTING.md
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
