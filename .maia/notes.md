::: plan Numbered lists
1. [x] **Build numbered lists in the core**
   - [x] A numbered form in the model, with its number
   - [x] Read and write `1.` lines on the port
   - [x] Shortcuts, Enter, Backspace and the `numbered` command
   - [x] Renumber after each edit
   - [x] Copy and paste
2. [x] **Draw numbered lists in the view**
   - [x] Render the numbers in `@tilia/editor`
   - [x] Chrome runs pass
3. [x] **Docs**
   - [x] Update the counts in EDITOR.md
4. [/] **Blocks: one value for a set of blocks** waiting
   - [x] Agree on the clash rule: the later set wins
   - [x] Agree on where Blocks lives: the core, drawings in tilia
   - [ ] `Blocks.t` and `Blocks.merge` in `@epure/editor`
   - [ ] `Page.read`, `Clipboard` and the shortcuts take one `Blocks.t`
   - [ ] `View`, `View.prepare` and `MarkdownField` take `~blocks` and `~rules` lists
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
