::: plan Blank lines
1. [x] **Paste a star list**
   - [x] A pasted line that starts with a star makes an item
2. [/] **Keep extra blank lines** waiting for a commit
   - [x] Scenarios in Page.yaml
   - [x] Read each extra blank line as an empty paragraph
   - [x] Write an empty paragraph as one blank line
   - [x] Show the blank lines at the top and at the end
   - [x] Scenario in the tilia Markdown feature
   - [x] Docs and DECISIONS.md
   - [x] Tell admin-46
   - [ ] Commit and build packages/tilia for admin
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
