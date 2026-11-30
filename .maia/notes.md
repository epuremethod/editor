::: plan Frontmatter lines, lists and drawer
1. [x] **Lines and lists in the fields**
   - [x] A text value is a markdown line (Block with host notations)
   - [x] A list of texts is a list of lines
   - [x] Enter and Backspace add, remove and join items
   - [x] YAML writes a changed item in place, keeps a flow list's form
   - [x] A view turned read-only draws as a reader sees it
2. [x] **Fix FrontFields after a host's redraw** gone with Block lines
   - [x] A field still writes after its host draws again at mount
   - [x] Find the cause: gone with the Block lines, per minidoc-2d
3. [x] **Edit toggle in minidoc** built by minidoc-2d
   - [x] Brief for minidoc's agent
   - [x] One page signal for editing
   - [x] A toggle on the page writes it
4. [x] **Frontmatter drawer in minidoc** built by minidoc-2d
   - [x] Brief for minidoc's agent
   - [x] Tell minidoc when FrontFields lands
   - [x] minidoc's look for lines and lists
5. [ ] **Link card** next goal
   - [ ] Remove ⌘-click and its hint
   - [ ] A card under a link with the caret: Open, Edit, Remove
   - [ ] onFollow for the host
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
