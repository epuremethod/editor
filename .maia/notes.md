::: plan Undo, copy and paste
1. [x] **Undo and redo** done
   - [x] History in the core: steps, words, 200 steps
   - [x] Undo through the three-way merge
   - [x] Cmd+Z and Cmd+Shift+Z in the view
2. [x] **Copy, cut and paste** done
   - [x] Copy writes markdown with the page writer
   - [x] Cut is copy and delete, one undo step
   - [x] Paste reads markdown with the page reader
   - [x] Paste keeps the forms of pasted blocks
   - [x] Paste in code and in cells stays text
   - [x] Copy, cut and paste in the view
3. [x] **Pen: tilia costs** 103 green
   - [x] Selection box as a derived on Pad
   - [x] Strokes held frozen
   - [x] Live points and curves outside the tree, with a counter
   - [x] Live layer through watch
   - [x] Batch deletes, clears and glides
4. [x] **Core: shared helpers** all green
   - [x] One splice and update that always settle
   - [x] Runs.reference, Diff module, one isStart, one isLink
5. [/] **Core: forms as capabilities** building
   - [ ] A Fields module for text split by newline
   - [ ] A capability record for each form
   - [ ] Delete, split, tab and move on one path
6. [ ] **Core: paste and input**
   - [ ] Split paste into adopt, flatten and insert
   - [ ] Move the input rules from the steps into Edit
7. [ ] **Block selection**
   - [ ] Core: a whole block is selected whole, and the core names the blocks a selection holds whole
   - [ ] View: a whole block draws a block selection, with no text highlight
   - [ ] minidoc: the look of a selected block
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
