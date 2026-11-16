::: plan Engine for a markdown text
1. [x] **The frontmatter, in the core beside Page**
   - [x] Read a frontmatter through an injected encoder
   - [x] Write a new value between the fences
   - [x] A JSON encoder
2. [x] **The YAML encoder, in @tilia/editor**
   - [x] Read YAML as JSON
   - [x] Write only the bytes of a changed value
3. [x] **The engine**
   - [x] An engine with no React holds the text, the pause and the save
   - [x] Expose the frontmatter and the host's value as tilia objects
   - [x] Write a change of the value into the text
   - [x] Expose the host's default value, and write it at the first change
   - [x] MarkdownField draws an engine, its own or the host's
4. [x] **The views of the frontmatter**
   - [x] Default fields above the text: text, number, date, yes or no
   - [x] Read-only fields for a person who may only read
5. [x] **The docs**
   - [x] A Frontmatter group on the Operations page
   - [x] Bring MARKDOWN.md and EDITOR.md level
   - [x] Send the admin session the final props and the import path
6. [x] **A new text merges, for minidoc**
   - [x] A new text merges with the typed words
   - [x] The frontmatter merges key by key
   - [x] A block put before the first block of a file keeps an empty line
   - [x] Tell minidoc and admin when it is built
7. [ ] **Still to do**
   - [x] Commit the editor work and the pen
   - [ ] Try the fields and the engine in a browser
   - [ ] Publish 0.1.0-beta.3, at Anna's word
   - [ ] Write the decisions in DECISIONS.md at the close
8. [x] **The pen**
   - [x] A finger tap on the page hides the tray, and the next one shows it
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
