::: plan Plan block
1. [x] **Copy**
   - [x] packages/pen: package.json, rescript.json (namespace Pen), vitest config
   - [x] Library: domain, ScribbleView, Browser, Icon, the two icons
   - [x] Playground: pages, lab, recorder, log, vite configs, cases
2. [x] **Split**
   - [x] ScribbleView takes ~onEvent, ~onPoint, ~tools and ~rows
   - [x] Styles: the library's sheet, the playground's theme import
3. [x] **Checks**
   - [x] 32 scenarios pass in the workspace
   - [x] The pad and the lab build and draw in Chrome
4. [x] **Lab page in the editor docs**
5. [x] **Tell lea the path and how to link it**
6. [ ] **Commit** waiting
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
