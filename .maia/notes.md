::: plan Pen: width, lanes, Teacher, selection
1. [x] **Width and lanes**
   - [x] Remove the scope setting and the Global switch
   - [x] Draw each stroke with its own color and width
   - [x] Make lanes 0 and 1 free
2. [x] **Teacher palette**
   - [x] Change the Teacher list in the script
   - [x] Write the Teacher row in palettes.js and Palette.res
3. [x] **Selection**
   - [x] Paint a filled area during the loop
   - [x] Select only at the lift
4. [x] **Pen page**
   - [x] Remove the mode from lanes.js
   - [x] Update PEN.md
5. [x] **Checks**
   - [x] Pen scenarios pass
   - [x] Docs build
6. [/] **Merge to main** waiting
   - [ ] Commit pen-scrub and pen-compass
   - [ ] Merge both into main
   - [ ] Remove the editor-pen worktree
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
