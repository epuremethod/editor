::: plan Pressure that feels like the pen
1. [x] **Move the normal pressure**
   - [x] Normal at 0.08 in the pen
   - [x] Build lea with it
2. [x] **Pressure trial**
   - [x] The normal pressure is a setting
   - [x] A new normal redraws the strokes with pressure
   - [x] Trial page: a huge pen, a slider for the normal, pressure on or off
3. [x] **Delete cross by the hand**
   - [x] Bottom right of the box for a right hand
   - [x] Bottom left of the box for a left hand
4. [x] **Set the chosen normal**
   - [x] Anna finds the value on the iPad
   - [x] Put the value in the defaults and build lea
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
