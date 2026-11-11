::: plan Pen
1. [x] **Teacher palette** built
   - [x] Picker on the Pen page
   - [x] Fixtures: contrast at place 4, orange from the page
   - [x] Five Teacher tokens: main, green, purple, orange, contrast
   - [x] Contrast at 10 o'clock, counter-clockwise order
   - [x] PEN.md and DECISIONS.md
   - [x] Tell lea the names are built
2. [ ] **Teacher order in the palette blocks** waiting
   - [ ] Find the view that starts at 1 o'clock
3. [x] **Width steps** built
   - [x] Four steps in each octave, 9 px each
   - [x] Width section on the Pen page at 100% zoom
   - [x] Same rule in the prototype
4. [x] **One finger chooses at the tap zone** built
   - [x] Scroll when the move is mostly up or down from empty paper
   - [x] Move only from a stroke or inside the selection's box
   - [x] Circle again from outside the selection
5. [x] **Glide after a quick lift** built
   - [x] Glide on with the finger's speed
   - [x] No glide after a rest
   - [x] A touch stops the glide
6. [/] **Try it on the iPad** waiting
   - [ ] Scroll and circle in the pen playground
   - [x] Same rule in the Pen page prototype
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
