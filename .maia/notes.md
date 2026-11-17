::: plan Lost pen strokes
1. [x] **Find the lost pen strokes**
   - [x] A test page, a robot and a script that finds each lost stroke
   - [x] A busy main thread loses strokes in Safari on the iPad
   - [x] No choice of touch listeners keeps the strokes of a busy page
   - [x] 100 ms of busy page keeps the strokes, 200 ms breaks them
   - [x] A journal in proc of what keeps the page busy
2. [x] **Find why Safari stops the pencil while the page is free**
   - [x] The freeze is in proc's journal: 22 touches with no contact, page free
   - [x] The freeze comes after a rest of 1 s, not in continuous taps
   - [x] No part of the save gives the freeze on the probe page
   - [x] Buttons in proc's header that run one test each
   - [x] The slow socket and the save are not the cause
   - [x] The touch listeners are the cause: 0 freeze in 40 rests without them
   - [x] The start and the end alone give no freeze: 0 in 38 rests
3. [x] **Fix and clean**
   - [x] Answer only the start and the end of a touch in the pen library
   - [x] Make proc's two-finger listener passive for the move of a touch
   - [x] Confirm the fix in proc with button 1, and the pinch of the board
   - [x] Remove the journal and the buttons from proc
   - [x] Delete the test page, the robot and its routes, and keep the journal and its parser
4. [x] **Keep the pressure after a reload**
   - [x] The pen file stores the pressures and not the flag of the stroke
   - [x] Store the flag in the pen file, for strokes saved after the fix
   - [x] A new stroke keeps its width after a reload in proc
5. [/] **Keep an app from the freeze** waiting for your word on the commit
   - [x] The rule for a host on the Pen page
   - [x] The pen warns in the console when it sees a freeze
   - [ ] Fix the gesture listeners of lea and lea-radif, in `pdfTiles.js`
6. [ ] **Watch**
   - [ ] See if the page or the server of proc stops again without the journal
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
