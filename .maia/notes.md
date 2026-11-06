::: plan A rule's data merges its value
1. [x] **Intention**
   - [x] SESSION.md intention
   - [x] Agreed
2. [x] **Fixture**
   - [x] tilia Merge.feature
   - [x] radif Conflict.feature
   - [x] Agreed
3. [x] **Technical**
   - [x] SESSION.md technical
   - [x] Agreed
4. [x] **Steps**
   - [x] tilia MergeSteps, World latex merge
   - [x] radif ConflictSteps, World merges and latex
   - [x] Agreed
5. [x] **Build** green
   - [x] Merge, Rule.merger, Conflict.atom
   - [x] Sections.prose, merges, merging(~rules), croquis
   - [x] 250 + 92 + 44 pass, browser 145 pass, 26 skipped
   - [x] DECISIONS, EDITOR.md, SESSION.md cleared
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
