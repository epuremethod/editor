::: plan Tray fixes
1. [x] **Fix the tray**
   - [x] A double tap opens the tools on the middle of the well
   - [x] All colors opens the next six hexagons as the pen enters a hexagon
   - [x] The width of a stroke follows the pressure
2. [x] **Greys of the tray**
   - [x] Three greys: selected, enabled, disabled
   - [x] Palettes and tools: dark grey when on, light grey when off, very light when idle
   - [x] Options of a well as small grey dots in its corners
   - [x] Frame of the selected well in the dark grey
3. [x] **Pressure curve of the trial**
   - [x] Width × (pressure / 0.163)^1.7, from 1/16 to 4 times
   - [x] The pressure follows the pen in 120 ms
   - [x] A first value held for 50 ms waits for the next one
   - [x] A mouse presses at the normal pressure
4. [/] **Check and try** waiting
   - [x] Tests green: 272 pass
   - [ ] A try on the iPad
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
