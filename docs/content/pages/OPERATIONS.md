# Operations

Every edit is a pure function on the model. This page shows each one as a
card: the document before, the act, and the document after. The cards are
drawn from the same YAML fixtures that `@epure/vitest` runs, under
`packages/editor/src/design/operations/`, so a card and its test cannot drift
apart.

## The notation

A fixture writes a document in a small notation. One line is one block, and
the text of the line is the block's text.

```text
Hello world
|Second one
```

- `|` is the caret. `{` and `}` hold a selection, and the two may sit in
  different blocks.
- A line may start with `@a ` to name its block. A line that names none gets
  a letter by position: `a`, `b`, `c`. Name the ids when the rule is about
  identity. When the `after` of a scenario names none, ids are not compared.
- A backslash keeps the character after it literal: `\|`, `\{`, `\}`, `\\`
  and `\@`.
- A line that ends in a lone backslash goes on in the next line, as in
  markdown. The block's text holds a new line there. The next line takes no
  prefix, even in an item: `- Every open ball is open.\` then
  `It is a neighbourhood of its center.` A line that ends in `\\` ends
  with a backslash and does not go on.
- An empty line is an empty block. A line that starts with `# `, `## ` or
  `### ` is a heading block, and one that starts with `- ` is an item of a
  list. The prefix is the block's form, not part of its text. A line that
  must begin with such a prefix as text takes a backslash.
- Marks are inline markdown, read as CommonMark reads them and written in
  one canonical form: `**bold**`, `_italic_`, `` `code` `` and
  `[text](href)`. An italic touched by a letter or a digit writes `*`. A set
  of marks nests in one order, link outside, then bold, then italic, then
  code. Bold and italic never open or close on a space, and two runs of one
  of them parted by spaces alone are one run. A marker that pairs with
  nothing is text, and only a marker that would pair takes a backslash.
- The side of the caret at a marker says which marks are pending. `**open|**`
  types the next letter bold and `**open**|` does not. Empty markers around
  the caret, `**|**`, hold a pending mark in plain text.
- The act is a word, with its argument in parentheses: `backspace`,
  `delete`, `enter`, `bold`, `italic`, `code`, `link(/open-sets)`,
  `heading(2)`, `paragraph`, `item`, `numbered`, `display`, `moveUp`, `moveDown`,
  `drop(c, above b)`, which carries a block as a drag of its grip does,
  `paste(...)`, `insert(latex, U \in \tau)`, `edit(a8f1, U \in \tau)`,
  `embed(image, src=r42)`, `use(f2.src, r57)`,
  `place(f2, {"width": "50%", "rotate": 90})`, `tab`, `shiftTab`,
  `cmdEnter`, `shiftEnter`, `kind(proposed)`, `resolve(b)`, `rowBelow`, `rowAbove`, `columnRight`,
  `columnLeft`, `deleteRow`, `deleteColumn`, `cells(b:0, c:14)`, which
  selects cells as a drag with Alt does, from one point to another, `up`,
  `down`, `shiftUp`, `shiftDown`, `shiftLeft`, `shiftRight`, `cmdShiftLeft`,
  `cmdShiftRight` and
  `input(For every ε| there is a δ.)`. Several
  acts make a list: `[enter, enter]`. The two arrows, `->` and `<-`, are acts
  too. The argument of `input` is plain text: the browser knows no marks, so
  none are read in it. It is the line the caret is in, and the other lines
  of the block stay. The argument of `paste` is a document in the notation,
  one line per pasted block.
- A scenario may carry `atoms`, the section's dictionary beside its
  blocks: an id, a format and a value. A value is a string or any other
  value, such as a dictionary. `atomsAfter` says what it holds after the
  act, and when absent the atoms are not compared. An atom the act mints
  takes `e1`, then `e2`. A pipe in an atom's string value is the caret of
  the box under it, so the box is open on that atom at that offset. The
  course writes a literal bar as `\lvert` or `\mid`.
- An atom may carry a `placement`: a JSON object, such as
  `{width: 50%, rotate: 90}`. An atom without one has an empty placement.
- A scenario may carry `uses`, the rows the atoms show: each under its
  key, the atom's id and a slot, such as `f2.src: r42`. `usesAfter` says
  what they are after the act, and when absent the uses are not compared.
- An id between double braces in a line, such as `{{`a8f1`}}`, is a
  reference: characters of the plain text under a mark of its own. It is
  read before the selection markers, so a selection may open right before
  one and close right after it. A line that starts with `:: ` is a display
  block, which holds one reference alone. A card draws a reference as the
  editor does, the atom rendered by its format, and never as its characters.
- A line that starts with `::: ` and a kind is the start of a callout:
  `::: note "Anna" 2026-11-07`. The author is in double quotes, the date
  follows it, and a source, a name and `annexe` after the date are kept as
  written. The lines after the start are in the callout, up to a line
  `:::` alone, which closes it and is no block. The caret may sit in the
  author, `"An|na"`, or in the date, and an empty field with the caret
  shows as `"|"` for the author and a lone `|` for the date. A card draws
  a callout as a frame over the rows of its start and its blocks.
- A line that starts with `- [ ] ` or `- [x] ` is a task, open or done.
- A line `---` alone is a rule, a block with no text. `---|` is a rule
  with the caret, which selects it. A paragraph that starts with three
  dashes takes a backslash: `\---`.
- A line that starts with `[^`, a label, `]:` and a space is the
  definition of a footnote: `[^cover]: `. The label holds no space and no
  `]`. A paragraph that starts like one takes a backslash: `\[^cover]: `.
- A line that starts with a number, a dot and a space is an item of a
  numbered list: `1. `. The first item of a list may hold any number, and
  each item under it holds the number before plus one. The reader refuses
  another number. `1. [ ] ` and `1. [x] ` are numbered tasks. A paragraph
  that must start with a number and a dot takes a backslash: `\2. `.
- A line that starts with three backticks or three tildes, or more, opens
  a code block: ```` ```python ````. The word after the fence is the
  language. The lines after it are the code, one line of the notation for
  each line of the code, up to a line with the same fence alone. An empty
  code is one empty line. A code line is plain text: no mark and no
  reference is read in it, and only `\|`, `\{`, `\}`, `\\` and `\@` take a
  backslash. The caret may sit in the language, ```` ```pyth|on ````. A
  card draws a code block as one frame over its lines.
- A line that starts with `¦` is a row of a table, since `|` is the caret.
  `¦` closes each cell, and one space stands on each side of a cell's text:
  `¦ The circle ¦ yes ¦`. An empty cell is two spaces, or the caret between
  two spaces. The first row is the header, and an `=` follows each of its
  bars: `¦= Example ¦= Compact ¦`. `¦:=` aligns its column to the left, `¦=:`
  to the right, and `¦:=:` to the center. A cell reads marks and references
  as a paragraph does. A literal `¦` takes a backslash. With the caret in a
  table, the argument of `input` is the cell the caret is in.
- Selected cells hold `«` right after the bar of their first cell and `»`
  right before the bar that closes their last: `¦ The unit circle ¦« yes ¦`
  then `¦ The real line ¦ no »¦`. The two cells are opposite corners, and
  the selection holds every cell between them. A header's `=` comes before
  `«`: `¦=« Space ¦`. One selected cell holds both: `¦« no »¦`. A table
  with selected cells writes no caret and no brace.

The text of every scenario comes from one course on topology. The course
needs what the editor finds hard: inline math, LaTeX blocks, letters composed
from several keys, callouts and schemas.

A scenario is the document before, the act, and the document after:

```yaml
- scenario: backspace at the start of a paragraph joins it with the previous one
  before: |
    Hello world.
    |Second one
  when: backspace
  after: |
    Hello world. |Second one
```


## Break

Shift-Enter makes a new line inside a paragraph, an item, a numbered item
or a task. The block stays one block, and its text holds the new line. Over
a range the range goes first. Backspace and Delete remove the new line as
one character. Enter still splits the block. A heading takes no new line.
In a table Shift-Enter adds a row, since a cell holds no new line in
markdown. On the port a new line is a backslash at the end of a line, and
the reader also takes two spaces there.

{{breakOps}}

## Callout

A callout sets a few blocks of the page apart and says what they are: a
note, a proposal, a quote. The section stays one flat list. A callout is a
start block, which holds the kind, the author and the date, and the blocks
after it that are marked as in it. No block holds blocks, so a selection, a
delete and a paste cross a callout's edge as they cross any block's. On
the port a start is its line, and each block in the callout is its row
behind `> `.

`::: ` and one of the host's kinds, then a space or Enter, make a callout at
once, with the caret in its author. Tab goes to the date and then into the
callout, and Shift-Tab goes back. An empty author or date writes nothing.
At a callout's edges, Enter on its empty last block leaves it, Backspace
at the start of its first block goes back to the date, and a block moved
up or down enters or leaves it one step at a time. A callout never holds
a callout. In the editor a click on the kind's label chooses another kind.

Three colons start every special block, not only a callout. A host declares
its own keys, each with its format, such as `tikz` for a figure. `::: tikz`
and a space make the host's block at once, with `::: tikz` as its first
line. `::: tikz Compactness` and Enter keep the rest, here a title. The
block is a display of the host's format, and the host's pane opens on its
source. A word that is neither a kind nor a key stays text.

{{calloutOps}}

## Caret

An arrow moves the caret one character, and at the end of a block it
crosses to the next one. Wherever it lands, by arrow or by click, the caret
takes the marks of its place: inside a bold, italic or code run at its end,
outside a link at its end, outside any run at its start. Cmd+B takes the
other side. After typing, the pending marks are the ones the last typed
character took. After a deletion they follow the character before the
caret. Up and down depend on line layout and belong to the view, not the
model.

{{caretOps}}

## Cells

A drag with Alt over a table selects cells, not text. The selection holds
a rectangle: every cell from the cell where the drag starts to the cell
under the pointer, row by row and column by column. A drag down one column
selects that column's cells. As the drag goes on, the far corner follows
the pointer, and a point outside the table leaves the cells as they are. The editor draws each selected cell as selected, with no text
highlight.

Shift+Up and Shift+Down in a table select cells, as in a spreadsheet. The
cell of the anchor stays, and the focus goes to the cell one row up or
down, in its column. A caret or a text selection starts from its cells. At
the header, Shift+Up changes nothing, and at the last row, Shift+Down
changes nothing.

Cmd+Shift+Left and Cmd+Shift+Right in a table first move the focus to the
start or the end of its cell. Pressed again, they select cells: the cell
of the anchor stays, and the focus goes to the cell one column left or
right, in its row. At the first column, Cmd+Shift+Left changes nothing, and
at the last column, Cmd+Shift+Right changes nothing.

Delete and Backspace clear the selected cells: their text goes, the grid
stays, and the caret goes to the start of the first cell. When the selected
cells fill whole rows, Delete and Backspace remove those rows instead. The
caret goes to the first cell of the row under them, or of the row above at
the end of the table. The header stays: its cells are cleared. A selected
column is cleared, not removed. Copy writes the selected cells alone as a
GitHub table. Their first row is its header, with the alignments of their
columns. Cut is copy, then delete, as one step.

A table pasted in a cell fills the cells from the caret's cell, to the
right and down. Its header is written as a plain row. Rows are added when
the pasted table runs past the last row, and columns are added when it
runs past the last column. The caret lands at the end of the last cell
pasted. A paste over selected cells clears them first, then fills from the
first of them. Text with no form pasted in a cell goes in at the caret.

{{cellsOps}}

## Code

A code block holds a short program, such as one that tests whether a cover
is finite. It is one block: its language, and the lines of its code. The
code holds no mark and no reference, and it keeps its spaces and its blank
lines. On the port the block is its fence, which keeps its character and
its length. In a callout each line of the fence is behind `> `.

Three backticks, a language, then Enter make a code block, with the caret
in its code. A fence is always code, even when its language is a key the
host declares: a host's block starts with three colons. Enter in the code makes a new line with the spaces of the line
before. Enter on an empty last line leaves the block, and Cmd-Enter leaves
it from any line. Shift-Enter makes a new line and never leaves the block. Tab writes two spaces, and Shift-Tab removes up to two at
the start of the line. The language is a field: Tab and Enter in it go to
the code, and Shift-Tab and Backspace at the start of the code go back to
it.

{{codeOps}}

## Comment

A comment is a callout of the kind `comment`: a remark on the text or a
change it proposes, often left by an agent. Its start holds the author and
the date, as any callout's does: `::: comment "Claude" 2026-11-12`. The
host declares the kind and says that it is removable.

A removable callout draws a × at the end of its head. A click on it, or
Enter or Space on it, resolves the comment: the start and every block in it go, as one edit and
one step of undo. The caret lands at the start of the block after the
comment, or at the end of the block before when nothing follows. A
document that held only the comment keeps one empty paragraph. A person
who may only read sees no ×.

`resolve(b)` resolves the callout whose start is `b`.

{{commentOps}}

## Copy and paste

Copy writes the selection as markdown, the way the file is written: marks,
list markers, headings, fences, GitHub tables and callouts. A selection
inside one block writes its runs alone. Cut writes the selection, then
removes it, as one step.

Paste reads markdown the way the file is read. Each pasted block keeps its
form, and a single line break parts two paragraphs. A line that ends in a
backslash or in two spaces goes on in the next line, as a new line in the
block. One pasted block goes
into the text at the caret. Several split the block: the first pasted block
joins the text before the caret, the last joins the text after, both the
way a join does, and the rest sit between as new blocks. When no text stands
before the caret, the first pasted block brings its form. A code block, a
table and a display join nothing. The caret lands at the end of what was
pasted. Over a selection, the selection goes first. Into a code block a
paste is text. A table pasted in a cell fills the cells from there, and
other lines pasted in a cell join with a space.

`paste(…)` pastes blocks given in the notation, `pasteText(…)` pastes the
markdown the browser hands over, and `paste` alone pastes what `copy` left.

{{pasteOps}}

{{clipboardOps}}

## Delete

Delete removes the character after the caret. At the end of a block it joins
the next block onto it, the mirror of backspace, and the caret stays where it
was. Over a selection, delete and backspace both remove it. A selection
across blocks trims the first block, trims the last, drops the blocks
between and joins the two ends. The first id survives.

{{deleteOps}}

## Display

A display is a block form, beside paragraph, heading and item: it holds one
reference alone and draws it as a block. A formula on its own line is a
display, and the same formula in a sentence is inline; the atom is the same
and its format says how it draws in each place. Only a block holding one
reference alone takes the form, and a block that no longer does, after any
edit, is prose again. Backspace at the start of a display joins it to the
paragraph above and its atom lands inline. Enter at its end opens a
paragraph under it. In the editor the form is Cmd+Alt+4.

{{displayOps}}

## Drop

A grip shows in the margin beside a block. A drag of the grip carries the
block, and a red line shows where it lands: above the block under the
pointer, or below it. Pen, finger and mouse drag the same way. Escape ends
the drag, and the block stays.

The blocks a selection covers go together when the grip is on one of them.
A callout's grip carries the whole callout. Above or below a callout is
outside it, and beside a block in a callout is inside. A callout never goes
into a callout. A row goes only among the rows of its own table, and a
header has no grip. No other block goes between two rows. A drop that
breaks a rule changes nothing, and no line shows there. Ids and offsets do
not change, so the caret stays where it was.

{{dropOps}}

## Embed

`embed` puts a new atom in a new display block, under the block that
contains the caret. The text of that block stays whole, and a selection
stays as text. An empty paragraph becomes the display block itself and
keeps its id. The caret lands after the atom, and an open box closes. The
core never makes the atom: the code that fills the port makes it, from a
pasted file, and the core places it. The atom's uses come by slot, and the
core writes each under the atom's key: `embed(image, src=r42)` writes
`e1.src`. `embed` knows no image, and it serves any atom that draws as a
block.

{{embedOps}}

## File

A host reads a markdown file into a section, and writes the section back into
the file. The cards of this group come from
`packages/editor/src/design/storage/Page.yaml`.

A card shows the file beside the blocks the editor holds. A block is its row on
the port, drawn as the editor draws it. Lines that the reader does not know are
one opaque atom, with their exact source. A file with no edit writes back the
same bytes. A host declares its callout kinds and its own `:::` keys: a `:::`
block of a declared key is one atom of the host's format, a `:::` block of
another key stays whole as markdown, and a fence is always code.

A card with an edit shows the file beside the file written after the edit. The
written lines that the first file does not hold have a color.

{{fileOps}}

## Footnote

A footnote is written as GitHub writes it. `[^cover]` in a paragraph is a
reference, and stays text in the model. A block that starts with
`[^cover]: ` is its definition: a block of its own form, whose label is
not text. In a file its text may go on in lines indented under it, and a
blank line ends it. A definition with a second paragraph is kept opaque.

`[^label]: ` typed at the start of a paragraph makes the paragraph a
definition. Backspace right after gives back the text. Enter at its end
opens a paragraph under it. A label with a space stays text.

The view draws a reference as its number, a link to its definition, and a
definition as its number, its text and a link back. The number is the
order of the first reference to its label. While the caret touches a
reference, the view shows its source.

{{footnoteOps}}

## Frontmatter

A file may start with a frontmatter: a few settings of the page between two
`---` lines, such as its chapter and whether it is revised. `Page` keeps the
frontmatter as text. The cards of this group come from
`packages/editor/src/design/storage/Frontmatter.yaml`.

The core knows the fences and no format. The host injects an encoder: a
`read` that turns the text between the fences into JSON, and a `write` that
turns a value back into text. `write` also gets the old text, so an encoder
can keep what the value does not say, such as a comment or the order of the
keys. `Frontmatter.read` gives the value when it is a map. A file with no
frontmatter, a text the encoder does not read and a list give no value.
`Frontmatter.write` puts the new text between the fences and keeps every
byte under them. A file with no frontmatter gets its fences and an empty
line.

The core holds one encoder, `json`, which writes with an indent of two
spaces. `@tilia/editor` holds a YAML encoder, its default. A change there
writes only the bytes of the changed value, so a comment, the order of the
keys and the spaces stay. The cards also use `lines`, a format of the tests:
one `key = value` on each line, and a comment after `;`.

A card shows the file beside the value it reads, or beside the file that a
new value writes. The written lines that the first file does not hold have a
color.

{{frontmatterOps}}

## Heading

A block has a form: prose, a heading with its level, or an item of a list.
The form is the line's prefix on the port and in the notation, and it is not
text in the model. Setting a form a block already has turns it back into
prose, so one key toggles. On a split the form follows the text: the half
that holds the title stays a heading, and an empty half is prose. Backspace
at the start of a heading turns it into prose and does not join; the next
backspace joins.

{{headingOps}}

## Input

Input is the browser's input event. The argument is the block that holds the
focus, as the browser left it: its whole text, and the caret or selection
inside it. The model diffs the old text against the new one to find the span
that changed, so marks move with it. Typing, composition, dead keys and
autocorrect all land here.

{{inputOps}}

## Item

An item splits into two items, so a list goes on. Enter on an empty item
leaves the list, and backspace at the start of an item turns it into prose.

{{itemOps}}

## Join

Backspace at the start of a block joins it with the previous one. The first
block keeps its id.

{{joinOps}}

## Markdown

A person who writes markdown types its markers, and the editor applies
them. Each rule is a shortcut: a pure function that takes the document
before an input and after it, and answers a new document or nothing. After
an input that inserted text, the editor tries its shortcuts in order, and
the first that answers wins. A deletion, a replacement over a selection
and a paste fire none. A client's blocks bring their own shortcuts, tried
before the markdown ones; without any, the list is the markdown shortcuts.
A scenario names its list in `shortcuts`.

At the start of a paragraph, a marker and a space change the form: `# `,
`## ` and `### ` make a heading of that level, and `- ` or `* ` makes an
item, and a number and a dot make a numbered item. The marker goes, and the text
after the caret stays. In a heading or
an item, the same characters stay text.

A closing marker turns the span before it into a mark: `**` or `__` bold,
`*` or `_` italic, and a backtick code. The span pairs as the reader pairs
it: it is not empty and neither starts nor ends with a space, an `_` after
a letter opens nothing, and nothing fires inside a code span. Marks inside
the span stay. The caret then sits after the mark with no marks pending,
so the next letter is plain.

A backspace right after a shortcut gives back the text as typed, markers
included, whichever shortcut fired. Any other act forgets it, and a
backspace then deletes as always.

{{markdownOps}}

## Marks

A mark extends when typing reaches its end, unless it is a link. No mark
extends at its start. A toggle over a selection adds the mark to all of it or
removes it from all of it, keeps the selection, and skips any code span. On a
caret a toggle stores a pending mark for the next typed character.
A period, a comma or a space typed at the end of a bold, an italic or a
code run extends it. Its key or its closing marker ends it: `_` or `*` for
italic, `**` or `__` for bold, a backtick for a code span. The keys are
Cmd+B, Cmd+I and Cmd+E.

{{marksOps}}

## Move

A block moves one place at a time. The blocks a selection covers move
together. Ids and offsets do not change, so the selection travels with them.
In a table a move takes a row among the rows. No key runs a move: Alt and
Cmd with an arrow move the caret, as in every other text field. A drag of a
block's grip moves it, as Drop shows.

{{moveOps}}

## Numbered list

A numbered list holds steps in order, such as the axioms of a topology. Each
item is its own block, and it holds its number. The list starts at the
number of its first item, as in markdown, and each item under it takes the
next number. Any other block ends a list, and so does the edge of a
callout. An edit that adds, removes or moves an item renumbers the items
under it.

A number, a dot and a space at the start of a paragraph make a numbered
item: `1. ` starts a list at one, and `3. ` at three. Under a numbered item,
the same characters make the next item, whatever the number. Backspace
right after gives back what was typed. A number and a parenthesis stay
text, and so do a number and a dot in an item, in the middle of a
paragraph, and in a block editor.

Enter at the end of a numbered item opens the next one, and Enter on an
empty one leaves the list. Backspace at the start of a numbered item turns
it into prose. The items under a block that leaves the list keep their
numbers, so a second list starts where the first one stopped, as the
markdown says. Cmd-Shift-7 toggles a numbered item, as Cmd-Shift-8 toggles
an item. A block numbered under a list, or between two lists, takes the
next number.

A numbered item takes a box as an item does: `[] `, `[ ] ` or `[x] ` at its
start make a numbered task, and a numbered task opens the next numbered
task, open. Copy writes the numbers the items show. On the port the list is
a markdown list: `1.` and `3.` are read, and `1)` stays opaque. A number
other than one directly under a paragraph stays text of the paragraph, as
CommonMark reads it.

{{numberedOps}}

## Place

An atom has a placement beside its value: a JSON object that the view
owns, such as the float and the width of an image. `place` replaces the
whole placement of an atom. It changes no block and no value. The core
never reads a key. It stores the placement, compares it and hands it to
the port, and a pasted reference copies it with its atom.

An atom holds no row id. The rows it shows are its uses, each under the
atom's key and a slot its rule names. `use` writes the row under one key
and leaves the other keys. It changes no block. Removing a reference keeps
its atom and the atom's uses.

{{placeOps}}

## Reference

A reference holds an atom in a block: the id between double braces, under a
mark of its own. The editor draws the atom by its format, and the browser
may not edit it. The caret never sits inside an atom.
What the arrows do at one is the format's to say. A format that enters,
such as a formula, opens its box on a value that is a string: right before
the atom opens it with the caret at the start of the source, and left after
the atom opens it at the end. Inside the box the arrows move through the
source, and at its edges they leave it, after the atom on the right and
before it on the left. Escape leaves after the atom. A format with a widget
of its own, such as a video, is skipped whole, and so is a reference to no
atom. Typing beside an atom lands outside it,
and a mark toggled over a range that holds one covers it whole. Backspace
after an atom selects it, and delete before one does the same, so nothing
invisible is ever removed; the next backspace removes it and leaves its
atom in the section. `edit` sets the value of an atom to a string and
changes no block, and in an open box it leaves the caret after what was
typed. `insert` mints an atom and places its reference at the caret; in the
editor it is Cmd+M, and the box takes the source. A pasted reference copies
its atom under a new id, with its placement and its uses, so two references
never share one atom by accident, and a reference to an atom the section
does not hold stays as it is.

{{referenceOps}}

## Rule

A rule parts two topics of a page with a line, such as the open sets and
the closed sets of a chapter. It is a block of its own form, with no text.
On the port its row is `---`. In a file a line of three or more `-`, `*`
or `_` reads as a rule and keeps its bytes. A new rule is written `---`,
and `***` on the first line of a file with no frontmatter, so that it never
opens one.

Three dashes or more, the whole text of a paragraph, then Enter, make a
rule and an empty paragraph under it with the caret. Backspace right after
gives back the dashes. Dashes with a word after them stay text.

A rule is a whole block, as a display is. A caret in it selects it. Up and
Down from a block beside it select it, and Backspace at the start of the
block under it and Delete at the end of the block above it do too. From a
selected rule the arrows go on to the next block. Backspace or Delete on a
selected rule leaves an empty paragraph with its id. Enter puts an empty
paragraph under it. A typed letter and a form key change nothing. Copy
writes `---`. A click on a rule in the editor selects it.

{{ruleOps}}

## Selection

A selection is two points, the anchor and the focus, and each is a place in
a block. A display is a whole block: it holds one reference alone, and a
selection holds it whole or not at all. A focus that lands in a display
moves to its far edge, away from the anchor, so a drag and a Shift-click
take the whole display. A focus back in the display that holds the anchor
selects the display alone. `focus(b, 0)` moves the focus as a Shift-click
or a drag does, and `held` names the whole blocks a selection holds.

Up and Down stop on a display: from the block above or below, they select
it whole, and from a selected display they go on to the next block.
Delete and Backspace over a selected display leave an empty paragraph, a
typed letter changes nothing, and copy writes the display as the file
writes it.

In the editor a first click on a display selects it whole. A second click
or a double click opens its pane, and a third click, a click outside the
pane or Escape closes it. The display stays selected. Enter on a selected
display opens no pane: it puts an empty paragraph under the display. A
pasted display opens no pane.

{{wholeOps}}

## Split

Enter splits the block at the caret. The first half keeps the id and the
second half takes a new one. Over a selection, the selection goes first.

{{splitOps}}

## Table

A table compares things in rows and columns, such as spaces and whether each
one is compact. The caret enters every cell, and a cell takes marks and inline
formulas as a paragraph does. No edit joins two cells or changes the number of
cells in a row. On the port a table is a GitHub table, and it keeps its column
alignments.

Tab at the end of a line that starts with a bar makes a table, with one cell
for each title and the caret at the end of the last one. A Tab inside a table
makes a new cell at the end of a row. A bar alone on a line, then Tab or a space, makes a table of one cell. Enter at the end of the same lines makes the same table and adds its first row,
with the caret in its first cell.

Tab goes to the next cell in the row, and in the last cell of a row it adds a
column. Up and Down go to the end of the cell above or below, in the same column. Enter
goes to the cell below. In the last cell of a row, the header included, it
inserts an empty row under that row and goes to the new row's first cell.
In the last row it adds a row from any cell. On an empty last row it leaves
the table. Cmd-Enter
leaves it from any cell. Shift-Enter adds an empty row under the caret's row
and goes to its first cell. Backspace at the start of a cell goes to the cell
before. Backspace or Delete in an empty cell removes its column when the column
is empty, or else its row when the row is empty. The header stays. A delete
over a range clears the text and keeps the grid. A drag with Alt selects
cells, as the Cells section says.

{{tableOps}}

## Task

A task is something to do, such as a proof the course asks for. It is an
item with a box, open or done. On the port it is a GitHub task: `- [ ] text`
or `- [x] text`.

Two brackets and a space at the start of a paragraph, an item or a
numbered item make an open task: `[] ` or `[ ] `. A ticked box, `[x] `, makes a done task. The text
after the caret stays in the task. Enter after the box makes the task too.
Backspace right after gives back what was typed. In the middle of a
paragraph, and in a block editor, the brackets stay text.

Enter splits a task, as it splits an item, and the new task is always open:
at the end, it opens an open task under it; in the middle, the second half
is open; at the start, an open task opens above. Enter on an empty task
leaves the list. A click on the box ticks the task, and a done task opens
again.

{{taskOps}}

## Undo

Cmd-Z undoes the last step, and Cmd-Shift-Z redoes it. The text, the atoms
and the caret come back as they were before the step. A step is one act:
enter, a paste, a mark, a move, a cut. Typing in one block is one step for
each word: a space, a punctuation mark or a move of the caret ends the word.
A move of the caret alone is no step. A new step leaves nothing to redo. The
history keeps 200 steps for each section, for the session. Undo applies the
step backwards to the document as it is now, so an edit that landed from
another client since then stays.

{{undoOps}}
