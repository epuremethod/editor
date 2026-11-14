::: plan Palettes
1. [x] **Reach every color**
   - [x] Find why strong colors are out of reach
   - [x] Make strength a share of the maximum in the playground
   - [x] Add the reach analysis to the Pen page
   - [x] Keep the halving ladder for Compass
2. [x] **One small palette selector**
   - [x] Put Ring, Teacher and All colors in the selector
   - [x] Remove Watercolor and the art palettes
   - [x] Update the Palettes and Compass sections
   - [x] Keep five lanes and align the Storage text
   - [x] Remove Fan from the playground and the page
3. [/] **Rings that follow perception** waiting for your eyes
   - [x] Make light and dark relative to the strongest color of each hue
   - [x] Keep the kind of color on the hue ring: vivid stays vivid, light stays light
   - [x] Update the Reach section and its numbers
   - [ ] Judge the yellow band in the light tints and the bands in the deep shades
4. [x] **Snapshot for lea**
   - [x] Give a picture of a rectangle of the pad: paper, backdrop and ink
   - [x] Add the snapshot button to the playground and the section to the Pen page
5. [ ] **Pen package** waiting for your review of the website
   - [ ] Mirror the share, the tone, the selector and the five lanes in `Rings.res`
   - [ ] Remove Fan, Gaps and the Color settings level
   - [ ] Keep the `watercolor@1` brush readable for older files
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
