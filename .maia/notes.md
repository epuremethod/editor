::: plan Plan block
1. [x] **A code span that holds a backtick**
2. [x] **Line becomes Block, with a tag**
3. [x] **A section editor with a prefix**
4. [/] **Commit, and tell minidoc and maia the hash** waiting
5. [x] **Callouts: intention, notation, drawing, fixture, technical**
6. [/] **Callouts: steps** waiting
7. [ ] **Callouts: model and notation**
   - [ ] Doc: the Callout form and the inCallout flag
   - [ ] Callout.res: read and write the start line
   - [ ] Form and Notation: the start line, the closing :::, ids by block
   - [ ] Storage: the > rows and their escape
   - [ ] Steps: tab, shiftTab, kind, input in a field, the callout shortcut
   - [ ] Storage examples pass
8. [ ] **Callouts: edits**
   - [ ] Callout.settle after every edit; spread blocks in Edit
   - [ ] Shortcut.callout
   - [ ] tab, shiftTab, kind
   - [ ] split, deleteBackward, deleteForward, deleteRange at the edges
   - [ ] moveUp and moveDown at the edges
   - [ ] Guards in a start: toggle, form, insert, embed, link, paste
   - [ ] The 31 callout scenarios pass, and the core suite
9. [ ] **Callouts: view**
   - [ ] Browser: the separator counts as one character
   - [ ] View: the frame, the label and its kinds, the byline, Tab
   - [ ] Dev page: kinds and a plain frame
   - [ ] Browser run: tab, shiftTab, input in a field
   - [ ] Chrome passes
10. [ ] **Callouts: docs**
   - [ ] operations.mjs draws callout cards; a Callouts section on the Operations page
   - [ ] EDITOR.md and DECISIONS.md
11. [ ] **Callouts: commit, and tell minidoc the hash**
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
