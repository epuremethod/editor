::: plan Reorder without the caret keys
1. [x] **Free the caret keys**
   - [x] Remove Alt and Cmd-Shift with Up and Down from the block move
   - [x] Remove Ctrl-Alt with an arrow from the table
   - [x] Update the docs and DECISIONS.md
2. [/] **A grip to drag** try it
   - [x] Build the drop and the grip
   - [x] Fix the drag along the margin
   - [x] The ghost is a tilted copy of the block, on top, and follows the pointer
   - [x] The grip never jumps back
   - [x] A row's ghost keeps its column widths and sits on the row
   - [x] A row's grip, menu and line sit at the table
   - [ ] Anna tries rows in a table
3. [/] **A menu on the grip** try it
   - [x] Agree on the intention, the scenarios and the approach
   - [x] Bind the steps
   - [x] Add a row above or below, remove the row
   - [x] Add a column left or right, remove the column
   - [ ] Anna tries the menus
4. [ ] **Shift-Enter is a line break**
   - [x] Agree on the proposal, after the grip
   - [ ] Scenarios
   - [ ] Build
5. [ ] **Block takes editable, for Lists**
   - [x] Anna agrees, after the grip menu
   - [ ] Scenario and build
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
