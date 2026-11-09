::: plan Markdown, then tasks
1. [x] **Move the file flow into the editor**
   - [x] Read a file into a section
   - [x] Keep every other block opaque
   - [x] Write the file back, with the same bytes when nobody edited it
   - [x] Make minidoc use the core's page and draw tables
   - [x] Update the Markdown page and the Editor page
2. [ ] **Tasks in the core**
   - [ ] Read and write a task as a GitHub task
   - [ ] Add the act that ticks a task, and its shortcut
   - [ ] Draw the box that a click ticks
3. [ ] **Edit the frontmatter**
   - [ ] Add the small helper in the editor that reads and writes it
   - [ ] Let a person edit it in minidoc's page editor
4. [ ] **maia uses the core**
   - [ ] Read maia's notes with the core's page
   - [ ] Read the plan through minidoc's blocks
5. [/] **Fix the pen freeze** waiting for a report
   - [x] Check the gestures, the timers and the save
   - [x] Add the Frozen word to the board in lea
   - [ ] Measure a freeze on the iPad
   - [ ] Remove the cause
   - [ ] Remove the Frozen word
6. [ ] **Update the lea app**
   - [ ] Convert the tries written since the migration
   - [ ] Make Wire carry the new file
   - [ ] Save and load the new file in lea
   - [ ] Give the theme of lea to the pen
   - [ ] Remove the path that refits raw points
   - [ ] Test the blend over a PDF on the iPad
:::

# Todo
- Inline reader: keep an unclosed mark as text. `Inline.read` panics on markdown it did not write: an underscore inside a word (`snake_case`), a bracket with no link after it (`[x]`), an unclosed backtick, a trailing backslash. Paste goes through the same reader.
- CommonMark keeps an underscore inside a word as text, and an unmatched mark as text. The editor's own writer escapes them, so only text written elsewhere fails: by hand, by Claude, or pasted.
- Until then, maia escapes such a line before the editor reads it (see `readable` in maia's `Notebook.res`), and the file keeps the escaped line.
# Open

what ? **hello**

# Plan
- [x] Close the atoms session.
- [x] Session 1: follow radif's compound kinds; rules parse with the app's function, and the placement is a JSON object the view owns.
- [x] Session 2: the markdown parser: the reader reads like CommonMark and never panics, and the writer escapes only what would pair.
- [x] Session 3: auto-format: shortcuts, markdown's and a client's own, in an ordered list.
- [ ] Later: links by Cmd+K, and $…$ and $$ for math atoms.
