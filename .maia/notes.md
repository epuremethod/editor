::: plan Plan block
1. [x] **A code span that holds a backtick**
2. [x] **Line becomes Block, with a tag**
3. [x] **A section editor with a prefix**
4. [x] **Commit, and tell minidoc and maia the hash** 16900d9
5. [x] **Callouts: intention, notation, drawing, fixture, technical, steps**
6. [x] **Callouts: model and notation**
7. [x] **Callouts: edits**
8. [x] **Callouts: view**
   - [x] Browser: the separator counts as one character
   - [x] View: the frame, the label and its kinds, the byline, Tab
   - [x] Dev page: kinds and a plain frame
   - [x] Browser run: tab, shiftTab, input in a field
   - [x] Chrome passes (201, 32 skipped)
9. [x] **Callouts: docs**
   - [x] operations.mjs draws callout cards; a Callout section on the Operations page
   - [x] EDITOR.md and DECISIONS.md
10. [/] **Callouts: commit, and tell minidoc the hash** waiting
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
