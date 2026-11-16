::: plan The tray is the pen's palette
1. [x] **Wells and a tap**
   - [x] `Tray` types and the first tray
   - [x] A tap gives the pen what the well holds
   - [x] The pen's color in the settings
   - [x] The picture, the line and the number of a well
2. [x] **The ring of a well**
   - [x] The hold of 150 ms, with the pen in the band
   - [x] The color along the band
   - [x] Clear, Line and More
3. [/] **The tools**
   - [x] Undo, redo, eraser, paint, pressure
   - [x] The Settings cell with the hand, the form and the theme
   - [x] The Teacher colors under the Picker cell
   - [x] The wet option of the host, off by default
   - [ ] Compass (P) under the Picker cell
   - [ ] A way to set the eraser's width
4. [x] **The place of the tray**
   - [x] Anywhere in the window, never out of it
   - [x] A drag draws no well again
5. [/] **The tray in HTML** tried with a mouse
   - [x] `TrayView` with one leaf for each well
   - [x] The two themes
   - [x] The dot at the press
   - [x] One turn of hues round the circle
   - [ ] A try with the pen on the iPad
6. [x] **The first ring leaves the pen**
   - [x] `Rings`, `RingsView`, `Pad`, `Gesture`
   - [x] The scenarios of Colors and Width, with 13 rewritten on the tray
7. [/] **The demo and the page**
   - [x] The demo uses the tray
   - [x] The Pen page says what is built
   - [ ] The lab uses the tray
   - [ ] lea and maia build again against the pen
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
