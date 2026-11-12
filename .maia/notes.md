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
3. [x] **Pen: tilia costs** committed
   - [x] Selection box as a derived on Pad
   - [x] Strokes held frozen
   - [x] Live points and curves outside the tree, with a counter
   - [x] Live layer through watch
   - [x] Batch deletes, clears and glides
4. [x] **Core: shared helpers** committed
   - [x] One splice and update that always settle
   - [x] Runs.reference, Diff module, one isStart, one isLink
5. [x] **Core: forms as capabilities** committed
   - [x] A Fields module for text split by newline
   - [x] A Behavior description for each form
   - [x] Delete, split, tab and move on one path
6. [x] **Core: paste and input** committed
   - [x] Split paste into adopt, flatten and insert
   - [x] Move the input rules from the steps into Edit
7. [x] **Block selection** committed
   - [x] Fixture: core whole.yaml and the view's Whole blocks
   - [x] Steps bound: core 8 and view 8 fail as expected
   - [x] Operations page: alphabetical, a Selection section, drawings, tables as grids
   - [x] Core: a whole block is selected whole, and the core names the blocks a selection holds whole
   - [x] A first click selects a display, and a second click, a double click or Enter opens the pane
   - [x] A third click on the block, or a click outside the pane, closes the pane
   - [x] Escape in the pane leaves the block selected
   - [x] Up and Down stop on a display as a block selection
   - [x] Backspace and Delete remove a selected block, and Cmd+C copies it
   - [x] Shift+click extends the selection up to and including the block
   - [x] A drag from a display continues the selection above or below
   - [x] View: a block selection with no text highlight
   - [x] minidoc: the look of a selected block
8. [x] **Comments** committed
   - [x] Fixture in operations: a few cases
   - [x] Core: Edit.removeCallout removes a callout and its body as one act
   - [x] View: a removable prop, and a × at the end of a removable callout's head
   - [x] A click, Enter or Space on the × resolves the comment
   - [x] The kind comment, with its author and date in the head
   - [x] A comment floats into the margin on wide screens
9. [/] **Cell selection and grid paste** green, not committed
   - [x] Alt+drag over cells selects cells
   - [x] Clear the selected cells
   - [x] Copy the selected cells as a GitHub table
   - [x] A pasted table fills the cells from the caret's cell, and rows grow
   - [x] A paste over a cell selection fills the selected cells
   - [x] A header row in the paste is written as a plain row
   - [ ] Shift+click extends a cell selection
   - [ ] Bold over cells marks the cells, not the text between
10. [/] **Table bugs** building
   - [x] Copy of a whole table keeps its header
   - [x] Up and Down go to the end of the cell above or below
   - [ ] Enter at the end of the last row's last cell adds a row, caret in its first cell
11. [ ] **Host block with no space**
   - [ ] :::model and Enter make the host's block
   - [ ] :::model and a space make the host's block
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
