::: plan Plan block
1. [x] **Caret after a shortcut in a shadow root**
   - [x] Line examples: a shortcut closed mid-line
   - [x] Ignore a stale selectionchange
2. [x] **Backspace over a mark's last letter**
   - [x] Line examples: Backspace over one-letter bold, italic, code
   - [x] Draw the line's block in an inner span
   - [x] Update the Line "draws" scenario
3. [x] **Checks**
   - [x] Core, tilia, radif and browser suites pass
   - [x] EDITOR.md and DECISIONS.md
4. [/] **Commit and tell minidoc the hash** waiting
:::

\# Todo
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
