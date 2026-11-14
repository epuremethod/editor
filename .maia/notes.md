::: plan Pen
1. [ ] **Numbered lists** on hold
2. [/] **Fix bugs** waiting for the iPad
   - [x] Show the selection at once in lea (tilia 6.0.2)
   - [x] Choose scroll or loop once, 20 px from the touch
   - [x] Never select a stroke by a touch
   - [x] Show the scroll/loop state machine on the pen page
   - [x] Keep the lane, the Compass color and the tool across a reload
   - [ ] Check the selection in lea on the iPad
   - [ ] Check scroll and loop on the iPad
   - [ ] Check the kept lane in lea after a reload
3. [x] **Paint the ink with WebGL2**
   - [x] GPU painter
4. [x] **Move a large ink group at once**
   - [x] Copy the loop before the ray cast
5. [/] **Delete cross** waiting for the iPad
   - [x] Place it beside the loop's end
   - [ ] Check it on the iPad
6. [/] **Glaze the ink over a PDF** waiting for lea
   - [x] Mode cover or glaze
   - [x] Backdrop: the host's tiles under the ink, on the pen's canvas
   - [x] Glaze the backdrop in the canvas
   - [ ] lea: lay the PDF tiles as a backdrop
   - [ ] Check a highlight over a PDF on the iPad
7. [/] **Shader effects** waiting for the iPad
   - [x] Ribbon, particles and screen passes in the pen
   - [x] Six live effects on the pen page
   - [x] Check and write effects in the playground
   - [x] lea: the check effect while the teacher checks, in preferences
   - [x] lea: the write effect while the pen writes, in preferences
   - [ ] Check both on the iPad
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
