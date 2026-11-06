::: plan Plan block
1. [x] **Intention**
   - [x] Enter: callback only, or split with both halves
   - [x] Outside change while editing
2. [x] **Fixture**
   - [x] Line examples in Storage.yaml and the operation fixtures
   - [x] Line.feature in tilia: what the line tells its host
   - [x] Atoms.feature: a line inside an atom
3. [x] **Technical**
4. [x] **Steps**
   - [x] Core steps: line examples, and no reference left in a line
   - [x] LineSteps.res, through the DOM
   - [x] AtomsSteps: a line inside a theorem
   - [x] Browser suite: line examples at /?line
5. [/] **Build** waiting
   - [x] Core: line mode in Inline, Notation, Storage, Edit
   - [x] View: line mode, editors inside atoms, prefixed block ids
   - [x] TiliaEditor.Line and the /?line page
   - [x] Every suite green; docs and decision written
   - [ ] Commit
6. [ ] **Tell minidoc** commit hash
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
