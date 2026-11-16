::: plan Editor: engine, rule, white space
1. [x] **An engine for a markdown text, with its frontmatter**
   - [x] The frontmatter in the core, through an injected encoder
   - [x] The YAML encoder, the engine and the default fields
   - [x] The Frontmatter group on the Operations page
   - [x] A new text merges with the typed words
   - [x] A host names the base of a new text
   - [x] The merge compares its three sides in one spelling
2. [x] **Faults from admin** built, not committed
   - [x] A pasted line with one to three leading spaces is prose
   - [x] A paste into an opaque atom writes no atom source into the file
   - [x] The writer drops the leading spaces of a paragraph
3. [/] **A horizontal rule as a block form** Anna tries it
   - [x] Three dashes and Enter make a rule
   - [x] A rule is a whole block for the keys
   - [x] A file's rule reads as a block and keeps its bytes
   - [x] The view draws a line
   - [x] A Rule group on the Operations page
   - [ ] Try a click and the look of the line in a browser
4. [ ] **A click in white space**
   - [ ] A click under the text makes empty paragraphs down to its height
   - [ ] The file keeps the empty lines, and the view draws them
5. [ ] **Still to do**
   - [ ] Publish 0.1.0-beta.3, at Anna's word
   - [ ] Write the decisions in DECISIONS.md at the close
6. [/] **The pen** Anna tries it, not committed
   - [x] A finger tap on the page hides the tray, and the next one shows it
   - [x] P, the hexagons of All colors, on the tray
   - [x] The form switch and the hexagon form leave the pen
   - [x] One ring at a time: each crossing opens a new ring behind the pen
   - [x] The selected color shows at the center of the ring
   - [x] A wide dot is round
   - [x] A hold opens only colors, under R and under P
   - [x] A double tap of the pen opens the tools as hexagons round the pen
   - [x] The Picker cell opens the hexagons of the palettes, with signs
   - [x] Settings at the far right, with a circle of six dots
   - [x] The Board (B) in the pen
   - [x] A sober look for the hexagons of a choice
   - [ ] A ring or a hexagon near the edge of the window is cut
   - [ ] lea and maia follow the new pen
   - [ ] Try all of it with the pen on the iPad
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
