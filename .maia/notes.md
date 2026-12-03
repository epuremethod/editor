::: plan Editor bugs and upgrades
1. [x] **Upgrade tilia to 6.0.3**
   - [x] pen, tilia and radif on 6.0.3
   - [x] old-minidoc core on 6.0.3, waiting for minidoc-2d's commit
2. [/] **Fix the radif editor** waiting for radif-dc
   - [x] Port the calls that radif replaced
   - [ ] radif brings withDrafts back
   - [ ] radif answers on the Inbox and the sharing calls
3. [/] **Spaces lost in a gdos cell** reload the gdos page
   - [x] A cell the person may edit keeps its spaces
   - [x] A cell the person may only read takes the host's white space
   - [ ] Spaces stay on the gdos page
4. [/] **Cmd+X in a block editor** reload the gdos page
   - [x] Two scenarios in Block.feature
   - [x] The native listeners use the latest render
   - [ ] Cmd+X works on the gdos page
5. [x] **Backspace over selected rows**
   - [x] Seven scenarios in cells.yaml
   - [x] Whole rows are removed, a part is cleared
   - [x] The 10 paste scenarios pass again
6. [/] **Shift+arrows in a table** waiting for minidoc main's editor.css
   - [x] Shift+Up and Shift+Down grow the selection by a row of cells
   - [x] Shift+Left and Shift+Right cross a cell edge in one press
   - [x] Cmd+Shift+Left and Cmd+Shift+Right select the next cell
   - [x] old-minidoc's editor.css draws selected cells
   - [ ] minidoc main's editor.css draws selected cells, for gdos
:::

# Todo
- A click in white space (decided 2026-11-16, note 89): a click under the last block makes empty paragraphs down to the click, with the caret in the last one. The file keeps the empty lines. A session of its own.
- Inline reader: keep an unclosed mark as text. `Inline.read` panics on markdown it did not write: an underscore inside a word (`snake_case`), a bracket with no link after it (`[x]`), an unclosed backtick, a trailing backslash. Paste goes through the same reader.
- CommonMark keeps an underscore inside a word as text, and an unmatched mark as text. The editor's own writer escapes them, so only text written elsewhere fails: by hand, by Claude, or pasted.
- Until then, maia escapes such a line before the editor reads it (see `readable` in maia's `Notebook.res`), and the file keeps the escaped line.
# Plan
- [x] Close the atoms session.
- [x] Session 1: follow radif's compound kinds; rules parse with the app's function, and the placement is a JSON object the view owns.
- [x] Session 2: the markdown parser: the reader reads like CommonMark and never panics, and the writer escapes only what would pair.
- [x] Session 3: auto-format: shortcuts, markdown's and a client's own, in an ordered list.
- [ ] Later: links by Cmd+K, and $…$ and $$ for math atoms.
