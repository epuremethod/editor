# The editor

The editor is a view over rows. A chapter of the course is a row, each of its
sections is a row, and a section holds its blocks in one field. Nothing is a
text blob. This page settles the words, what lives in the store, how two
copies of a section merge, and how the browser is kept out of the model. The
Operations page holds the contract, one card per edit. The section "Where it
stands", near the end, says which of this exists and which is still a plan.

Three packages share the work, and the dependency runs one way.
`@epure/editor` is the core: the types, the pure model, the notation,
markdown in and out, and one small storage port of plain data. It depends on
nothing, and it is the third instrument of the method beside `@epure/vitest`,
which runs the scenarios, and `@minidoc/core`, which publishes them: this
one writes them. `@tilia/editor` renders: React over contentEditable, input
events into acts, the block views keyed by id through tilia. `@radif/editor`
fills the port with rows and adds what only radif can give: drafts, proposals,
sharing, a section in two documents.

## Vocabulary

A **document** is a row that orders sections. A chapter of the course is a
document. A book is a document too, with chapters attached to it in place
of sections, because a row may name a row of its own class in `parents`.

A **section** is a row, and it is the unit of everything social. It is what a
person shares, drafts, proposes or transcludes. It is also the smallest thing
radif syncs, merges and reaches on its own. A section keeps its blocks in one
field and its atoms in another. The definition of a topology with its three
axioms is a section. The proof of a theorem is a section. A section has no
heading level and no nesting. Its heading, when it has one, is a block inside
it.

A **block** is one element of the first field: an id and a content. It is the
smallest thing the editor renders, and the thing the Operations page draws one
line for. A block has a form. A **paragraph** holds prose. A **heading** holds
a title at one of three levels. An **item** is one line of a list. A
**task** is an item with a box, open or done. A **numbered item** is one
line of a numbered list, and holds its number. A **display** holds one reference alone and draws it as a block: a formula on
its own line, a video, a quiz. Paragraph is the everyday word for the common
block. The model says block. The form is the line's prefix on the port, `# `,
`- `, `- [ ] `, `- [x] ` or `1. `, and is not text in the model: offsets count from
the first letter.

The content of a block is **runs**: plain text and a list of **marks**. A
mark is a kind, such as bold, italic, code or link, over a span of the plain
text, counted in characters. The **caret** and the **selection** are offsets
in the same plain text, so they map onto the rendered text one to one.

An **atom** is one element of the second field: an id, a format, a value
and a placement. It is the one piece the browser may not edit. A formula is
an atom of format `latex`, and its value is the LaTeX source. An image is
an atom of format `image`. The value is JSON of the format's shape: a muse
score holds its options beside its text. The **atoms** of a section are a
list keyed by id, and the editor mints those ids as it mints a block's.

A **placement** is how an atom sits in its block, the same for every
format: a float, a width and a rotation. It is a JSON object. The view
reads the keys it knows, and keeps the others. The core never reads it.

A **use** is a row an atom shows, under the key `<atom id>.<slot>`, such as
`p.src`. An atom holds no row id. The uses of a section sit beside its
atoms, and the same row may stand under two keys.

A **rule** is what the host knows about a format, in two parts. Its data
parses and encodes the value. Its view draws the atom, and may give an
editor, drawn in place of the drawing where the person may edit, and a
pane, drawn for the selected atom. It also knows which slots it uses.
The app chooses its parser, such as a Sury schema. The core knows no rule.
An atom whose format has no rule draws as missing, an atom whose value its
rule refuses draws as invalid, and either passes through a save
unchanged.

A **shortcut** turns what a person typed into the edit it stands for: `## `
at the start of a paragraph into a heading, `**open**` into bold, or a
host's own marker into a formula or a score. It is a pure function of the
input in the core. The editor tries the shortcuts of the host's blocks
first, then the markdown shortcuts.

**Blocks** are what a package adds to the editor: its own `:::` blocks,
each with the format of its atom, its callout kinds with their labels, the
formats and the notations of its atoms, its shortcuts, and in the view the
rules that draw its atoms. A package exports blocks, and a host gives the
editor a list of them, such as minidoc's drawings and a course's own
theorems. A merge of blocks gives blocks. When two blocks name the same
thing, the later blocks win. A host never wires the pieces itself.

A **reference** is how a block holds an atom: `{{`a8f1`}}`, the id between
double braces, as characters of the plain text under a mark of its own. A
reference inside a sentence is inline. A reference alone in a display block
is a block. The atom is the same in both, drawn by its rule for its place,
and its value never sits in the block. The caret sits before or after an
atom, never inside. A value that is a string, whose rule has no editor and
no pane, is edited in a box the editor opens under the atom.

**Expansion** is for later. A rule may answer a reference with more text to
read, so that a template names other atoms, and a letter or a résumé is
written from one. The word is settled here, and nothing on this page uses it
yet.

The field that holds the blocks is a **keyed array**: an ordered list, each
element keyed by its id. The order is the array. An id never moves from one
content to another.

```schema A chapter, one of its sections, and what the section holds
Document Chapter 2, topological spaces
  Section Definition of a topology [position a0]
    a # Definition
    b A topology on a set X is a collection τ of subsets of X, called open sets, such that:
    c $$\emptyset \in \tau \quad\text{and}\quad X \in \tau$$
    d Any union of open sets is open. Any finite intersection of open sets is open.
    e ~ Video The three axioms, drawn
    Video The three axioms, drawn
  Section First examples [position a1]
    a The discrete topology holds every subset of X.
    b The indiscrete topology holds only ∅ and X.
```

## Rows and reach

Two things run through the tree above, and they are not the same thing. Reach
is the graph: an edge from the chapter to each section, and from a section to
the video it embeds. Structure is a relation: each section names its chapter
in its `parents` field, with a position beside the name. The graph says who
may see what. The relation says what comes before what. Neither does the
other's job.

Order lives on the child, not on the parent. A section's entry for a parent
holds a string position, a fractional key that always has room for one more
between two neighbours. The children of a chapter are one indexed hop back
along that relation, sorted by position. Inserting a section writes one row,
the section, and its parent edge. The chapter row is not touched. This
is what lets a contributor with `append` add a section, and what lets a
proposed section place itself. It also means a reader who cannot reach a
section never receives its id, since the entry that orders it travels with the
section.

Sharing is one edge into the section. Whoever the edge reaches sees the
section and everything under it, so the video and the quiz come along without
another write. Transclusion is a second entry in `parents`: the same section,
in two chapters, at a position in each. The entries merge per parent, so a
move in one chapter and a share into another both survive.

```schema One section in two chapters, and the exercise it embeds
Document Chapter 2, topological spaces
  Section Exercise: is the cofinite topology Hausdorff? [position a3] [same row]
    a Let X be infinite and let τ hold ∅ and every set with finite complement.
    b ~ Quiz Pick two distinct points and try to separate them
    Quiz Pick two distinct points and try to separate them
Document Chapter 5, separation axioms
  Section Exercise: is the cofinite topology Hausdorff? [position a0] [same row]
```

## Inside a section

The keyed array is the section's whole content. A text block holds runs. An
embed is a display block whose reference names an atom. The atom's
placement says where and how it appears, such as a width or a float. The row it shows
is a use, and the row holds the content, the video's file or the quiz's
questions, in fields of its own class with their own validation. Nothing is
stored twice. The atom says where and how the row appears. The row says
what it is.

Ids are minted by the editor and never change. Enter splits a block, and the
first half keeps the id while the second half takes a new one. Backspace at
the start of a block joins it with the previous one, and the first id
survives. A move inside the section is a change of place in the array, with
the id untouched. These three rules are what makes the id something a later
merge can rely on.

Shift-Enter, `Edit.lineBreak`, makes a new line inside a paragraph, an item,
a numbered item or a task. The new line is a newline in the block's text,
so the block keeps its id, and Backspace and Delete remove it as one
character. A heading and a block editor take none. `Page` reads a backslash
or two spaces at the end of a line of a paragraph or an item as a new line,
and writes a backslash. The view draws the newline as a line break.

An embed and its row have separate lifetimes. Deleting the embed leaves the
row under the section, so that undo can bring the block back and find its
row waiting. A row under a section that no embed names is dangling, and a
sweep or an explicit remove clears it. The other way round, a section whose
embed names a row that has not arrived yet draws a placeholder from the
dictionary's class, and fills it when the row lands.

```schema A text block, an embed, and the row the embed draws
Section Compactness
  a A space is compact when every open cover has a finite subcover.
  b ~ Video Covering the circle
  c Compactness is preserved by continuous images.
  Video Covering the circle [width wide] [caption The circle, covered by arcs]
```

## Merge

Radif merges a record three ways against the base it keeps. A plain field
takes the newer stamp, and two edits to one field conflict whole. This is
the only way built today. A text field will run diff3, so two edits to
different places in one paragraph both land, and two edits to the same place
surface as a conflict. The keyed
array is the third way. The last two are the merge work this editor asks of
radif.

A keyed array merges entry by entry first, and as texts second. Against the
base, every entry outside the longest run still in base order has moved, and
each side's moves are played after the entry before them. Then every id
whose text changed on both sides runs diff3 over its words. The atoms of a
section are a second keyed array and merge the same way. So a conflict lands
on one block or one atom, not on the section, and the view can show it in
place.

The word-level merge makes a conflict rare. Radif keeps one when it
happens. A row that lands over a local edit is merged in the client, and
any conflict breaks the save whole: the record takes the remote row, and
the person's whole edit waits on the device until the app resolves or
discards it (radif's rule D19). No push carries it, and it survives a
reload. A later write to the record pushes as any edit does. Radif keeps
three rows: the original the edit was made over, the person's edit, and
the remote row as it landed. It exports a prose's merge, word by word,
which answers a merged text or a clash. An app registers a merge for a
custom value by its format.

An atom is a compound of its value and its placement, which belong
together as a price and its currency do. When both sides change an atom,
a part that both sides changed goes to its own merge: the value to its
rule's `data.merge`, the placement field by field. A part that one side
changed is taken only when it is the one part that differs. So a formula
fixed on one side and floated on the other conflicts. A rule with no
merge conflicts whenever both sides change its value. The uses are
entries of their own, merged by key.

The editor shows a conflicted section as it stands, with a conflict pill.
Only the person changes it, and it saves as always. Clicking the pill
shows the conflict. Every entry that any of the three versions holds takes
its place. Above each entry whose versions are not all the same, two
smaller versions sit side by side: Before, from the base, and Your edit.
A version that does not hold the entry says "removed". The versions can be
read and copied, not edited: an atom's version shows its rule's pane
read-only. A version that equals another says so. Where radif's merge of
Your edit over the entry answers a value, Your edit shows a merge button,
and only a click writes it into the section. The button never merges
more than radif does: it applies the merge of one entry that a clash
elsewhere in the row held back. With several conflicts, prev
and next step through them. No git markers enter the text. Only Done ends
the conflicts. Saving does not.

The radif binding reads the rows radif keeps and hands the view each
conflict as two sections, the original and the edit, with a merge built on
radif's prose merge for blocks and on the rules for atoms. It gives radif
the same rule merges and the placement merge. The view shows the record as it stands as the third. The view draws
the rest from that, for any host: a proposed draft is the same three
versions. The core knows nothing of conflicts.

The shapes to name are few. Edited here and deleted there is a conflict.
Moved here and moved there is a conflict. Inserted at the same gap by both is
an interleave: the merge takes a fixed order, and a person fixes the order in
seconds. Two concurrent splits of one block at the same point produce two new
ids with the same text, one after the other. It is rare, it is visible, and
it is the price of an id that never drifts.

```flow From a keystroke to another reader's screen
runs | the block the editor holds while it has focus
keyed array | the section's one content field
record | one row, synced whole and merged against its base
binding | one tracked entry per block, keyed by id
view | only the block whose entry changed re-renders
```

A remote edit landing in the block that has focus is the delicate case. The
local runs stay the source while the block is focused. The merged text
arrives, a diff of the old text against the new gives an offset map, and the
caret moves through it. The typist never sees the caret jump.

## The port

The editor and its host meet at one boundary, and a section crosses it as a
list of blocks, each block its id and its text in canonical markdown. The
host stores strings and never sees a mark. The editor reads a block's
markdown into runs when it renders it, and writes runs back to markdown when
it hands the block out. Runs never leave the editor.

```schema What crosses the port: a section, one id and one markdown string per block
Section compactness
  a A space is compact when every open cover has a finite subcover.
  b **Compactness** is preserved by continuous images.
  c ~ Video Covering the circle
```

The port itself is two things, both plain data. The sections the host has
given the editor to edit, by id, and one call, `update`, that the editor
makes with the sections an act changed, whole, once per act. The core
observes nothing. Making a change re-render is the rendering binding's job:
it holds the sections in a tilia tree, re-reads a section the host wrote,
and re-renders the blocks whose entries changed. An in-memory store for
tests is the same port with `update` writing back into the sections.
Debouncing keystrokes is the host's choice, not the editor's.

```flow One act, from the key to the host
act | enter, a typed letter, bold over a selection
model | a pure edit on runs and offsets
section | the changed blocks written back as markdown
update | the host receives the section, whole
```

A row that lands goes through the host's `merge`, with the base, the row
and the displayed section. A host's merge must keep a local atom that
neither the base nor the remote holds. A paste into an empty paragraph
keeps the block list, so its atom stays unsaved until the host saves, and
a row that lands in that time would otherwise drop it.

Atoms are opaque to the editor. An atom crosses the port as its id, its
format, a JSON value and its placement, and the section's uses cross
beside the atoms. The editor draws an atom through the rule the host gives for its
format, and never asks what a use's row id means. The radif binding writes
the uses from the atoms on each save, and drops every `p.*` use once the
section no longer holds `p`.

## Files

Markdown is the file and interchange format, not the storage format. Pack
writes a section as plain markdown: a paragraph per block, a heading with its
hashes, a formula between double dollars, and an embed as a fenced block named
`radif` that carries the row's id, its class and its placement. Block ids stay
out of the file, so the file a human or an AI edits stays clean. Unpack
matches the edited text back to ids by diff against the previous pack:
`Identity.read` takes the base section and the edited lines, and gives
each line the id of the base block it was. A block keeps its id through an
edit that leaves at least half of its words, a move, a split and a join.
A fence
with no id names a row that does not exist yet, so unpack mints the row from
the fence's class and parameters and writes the id back on the next pack.

Pack is canonical. The serializer has one form for each set of marks and one
order for the keys of a fence, so a hand-edited file that used another style
produces no merge noise once it has been through unpack and pack once. The
reader follows CommonMark, so a file written elsewhere reads as another
tool shows it. A marker that pairs with nothing is text, and the writer
escapes only a marker the reader would take as markup.

A host that edits a markdown file in place uses `Page`. `Page.read` turns the
file into one section and keeps the lines of each block. `Page.write` turns the
section back into the file, so a block nobody edited keeps its bytes. Its reader
knows a short list of line shapes, and other lines stay opaque, as atoms that
hold their source. The Markdown page says how.

An atom has a form in the file. In a line it is `{{`format value`}}`, for a
format the host names, and the value may hold several lines, empty lines
included. A **notation** is a shorter spelling that the host's blocks add as data: a
format, a start, an end, and whether it is a block. With `$` and `$`, the
file's `$\pi$` is an atom of format `latex`. The section holds only the
reference and the atom, and `Page.write` spells the atom again. `Page.read`
takes the host's `mint` and a base section: a block that stays keeps its id,
and so does an atom whose format and value stay.

## The input layer

The browser is an input device, not the model. A section renders into one
contentEditable root, one paragraph per block, keyed by the block's id. A
paragraph holds exactly the plain text of its block, wrapped in the tags its
marks call for and nothing else: no marker characters. That keeps the offset
map one to one. An atom is the one exception, and it keeps the map by a
rule: the element that draws an atom counts as the characters of its
reference, whatever it shows, and the caret sits before or after it. Chrome
holds no caret beside an atom at the edge of a block unless a text node
stands there, so a zero-width space is written on each side of an atom, and
the bindings count it as nothing. The browser edits text inside a paragraph
and is allowed nothing beyond that; every change of structure is the
model's.

Every input announces itself as a `beforeinput` event with a type, and the
type decides who edits. A structural type is prevented and applied to the
model as an act: a paragraph break is `enter`, a backspace at the start of a
block or over a selection across blocks is `backspace`, a delete at the end
is `delete`, a paste is `paste`, and a mark toggle is `bold` or `italic`. A
text-level type reaches the DOM, and the model reads the block back on the
`input` event that follows: a typed letter, a replacement from autocorrect,
a dead key, a deletion inside a block, a deleted word. The Operations page
calls that act `input`: the block as the browser left it, whole, with its
caret. The model diffs the old text against the new one to find the span
that changed, so marks move with it, and typing, composition, dead keys and
autocorrect all land on the same edit. IME composition only waits: the
browser composes, and the block is read back on `compositionend`.

The block the browser touched is then rebuilt from the model rather than
patched. React reconciles against what it rendered last, not against what
the browser did, so a patch after a native edit doubles a character at a
mark boundary. A block whose content changed takes a new key, its DOM is
built again from runs, and the selection is restored from model offsets.

One more rule keeps the two in step. A key can arrive before the
`selectionchange` that follows the previous one, so every handler first
brings the model's selection level with the DOM's, and only then decides
whether a backspace is a join or a deletion.

Every edit is a pure function on the model: input, delete backward and
forward, split, join, toggle a mark, set a link, move a block, paste, place
the caret, step it. No function touches the DOM, and every one of them is
tested with no browser before it is tested with one.

A block moves by its grip. The view draws one grip in the left margin,
outside the editable root, so it never enters the text. It shows beside the
block under the mouse, or else beside the block that holds the caret. An
empty strip, `editor__gutter`, fills the margin under the grip, so a move
there reaches the view. In the margin, on the grip and in a gap between
blocks, the block level with the mouse counts.
Typing hides it until the mouse moves or the caret goes to another block.
A drag of the grip listens to pointer events on the document, so a mouse, a
pen and a finger take one path. The block level with the pointer counts,
wherever the pointer is across the page, so a drag along the margin works.
The top half of that block means above it, and the bottom half below it. The view asks `Edit.drop`
whether a place changes the document, and draws a line only where it does.
Letting go applies the drop as one undo step. Escape ends the drag and
drops nothing. The rules are the cards of the Drop group on the Operations
page.

## Marks

A caret holds pending marks: the marks the next typed character takes. It
takes them from its place, whether an arrow or a click put it there: inside a
bold, italic or code run at its end, outside a link at its end, outside any
run at its start. So a mark extends when the caret types at its end, unless
it is a link, and never extends at its start. A period, a comma and a space
extend a bold, an italic or a code run, and a space in code is content.
The mark's key ends it. A closing marker typed at the run's end ends it
too, and the marker is not inserted: `_` or `*` ends italic, `**` or `__`
ends bold, and a backtick ends a code span. A dead backtick and the key
after it end the span, and that key stays after it. In a bold italic run,
`_` ends only the italic. A backspace right after gives the marker back as
a letter. After typing, the pending marks are
those the last typed character took; after a deletion they follow the
character before the caret.

The keys are Cmd+B, Cmd+I and Cmd+E. On a selection they toggle the mark
over it, skipping code spans; on a caret they change the pending marks, and
so take the other side wherever the caret sits. An empty run never exists in
the model, which is why the DOM
never needs a zero-width space to hold one.

Marks do not apply inside a code span. Toggling a mark over a range that
contains a code span skips the span. Overlapping marks are fine in the model.
Markdown cannot say them, so the serializer splits at every boundary, emits
each segment with its full set of marks, and merges adjacent segments whose
sets are equal.

Bold and italic never open or close on a space, in the model as in the file,
because CommonMark refuses `**bold **`. Two runs of one of them parted by
spaces alone are one run. So typing a space at the end of a bold run leaves
the space plain and keeps bold pending, and the next letter rejoins the run
across it. A code span and a link keep their edges, since a space inside them
is content.

## Across blocks

One `selectionchange` listener on the document is enough. Each paragraph
carries its block's id, and the listener resolves the anchor and focus nodes
of the selection to their blocks and offsets, then places the model's
selection there. Because the section is one editable root, a selection
across blocks is the browser's own and needs no drawing. Chrome puts an end
between two blocks when the pointer is beside a table or in the gap above
it. The earlier end is then the start of the block after it, and the later
end is the end of the block before it.

A delete over a selection that spans blocks trims the first block, trims the
last, deletes the blocks between and joins the two ends. A letter typed over
such a selection does the same and then lands in the joined block. Arrow left
and right are the model's, one character at a time, and cross to the next or
the previous block at the edges. Arrow up and down are the browser's, since
they depend on line layout, and the model only places the caret where they
put it. The model takes them in a table and beside a whole block.

A display is a whole block. Its text is one reference, and a selection
holds it whole: an end that lands in a display moves to its far edge, away
from the other end. So a drag and a click with Shift take the display
whole. A first click on a display selects it whole, and shows no pane. A
second click or a double click shows its pane. Enter on a selected display
puts an empty paragraph under it, with the caret in it. Down from the block
above a display selects it, and so does Up from the block below. Up or
Down from a selected display puts the caret in the block past it. A letter
typed over a selected display changes nothing. Delete removes it and leaves
an empty paragraph. The view outlines a selected display and draws no text
highlight in it. `Behavior` says which forms are whole, and `Edit.held`
names the whole blocks a selection holds.

A rule is a whole block too, with no text. Its row on the port is `---`.
Since it has no text, a caret in it holds it. The arrows, Enter and a
typed letter then do what they do with a held display. Backspace at the start of the
block under a rule selects the rule, and so does Delete at the end of the
block above it. Backspace or Delete on a held rule leaves an empty
paragraph with its id. A form key leaves a rule as it is. The view draws a
rule as a `div` of class `rule` that holds a line break and no text, and a
click on it selects it.

The browser starts no selection from an atom, so a drag that starts on a
display is the view's. The view follows the pointer and moves the focus to
the point under it, where the browser would put a caret. The selection
holds the display whole and runs above or below it. Back over the display,
it holds the display alone. A drag shows no pane, so a second click shows
the pane when the button comes up.

Block-selection mode, where any selection that leaves a single block turns
into a selection of whole blocks, is planned and not built.

## Copy and paste

Copy writes the selection as markdown in `text/plain`, with the writer of
the port, and the page as drawn in `text/html`. `Clipboard.copy` cuts the
selection into a small document and writes it with `Page.write`. A selection
inside one block writes its runs alone, with no form. A display selected
whole writes as a display. Selected cells write as a GitHub table of
their own. A selection over
several blocks writes their forms: a heading's hashes, an item's dash, a
code block's fence, a GitHub table, and a callout's start and close. A code
block, a table or a callout's start that the selection reaches comes whole.
Rows copied without their header take it first, so they write as one
table.
A caret copies nothing. Cut is a copy, then the delete over the range, as
one undo step.

Paste reads `text/plain` with the reader of the port, `Clipboard.read`, so
any markdown that the port reads, a paste reads too. Each line of prose is a
paragraph of its own, as text from another app means it, unless it ends in
a backslash or two spaces: then the next line goes on in it. `Edit.paste`
takes whole blocks. One block of prose goes into the text at the caret.
Several split the current block: the first pasted block joins the text
before the caret, the last joins the text after, both the way a join does,
and the rest sit between as new blocks. A pasted block keeps its form. The
first takes the form of the block it joins, unless no text stands before the
caret and it brings a form of its own. A code block, a table and a display
join nothing. A pasted atom takes a new id. Into a code block a paste is
its text, and into a callout's start its lines join with a space. A table
pasted in a cell fills the cells from there, as the Tables section says,
and other lines pasted in a cell join with a space.
The reader takes the host's blocks, as a file's does, so a paste reads
their kinds, their `:::` blocks and their notations. Reading `text/html`
from other apps is still to come.

A paste inside the same section is a change to one keyed array. A paste into
another document must clone the rows its embeds name under the new section,
because a reference alone may point at a row the reader of the new document
cannot reach. Pasting a book is thousands of blocks, hundreds of sections and
a few rows for its videos in one batch, and the batch must be comfortable.

## Shortcuts

Markdown typed in a block applies itself. The shortcuts run in the model
after the `input` act, on the text before the caret, and never look at a
key: a dead key or an IME composes first, so a marker that is a dead key
on one keyboard and a character on another arrives the same. Only an input
that inserted text at a caret tries them. A deletion, a replacement over a
selection and a paste try none. The first shortcut that answers wins, and
one fires per input.

`# `, `## ` and `### ` at the start of a paragraph make a heading, `- `
or `* ` an item, and a number and a dot a numbered item. `[] `, `[ ] ` or
`[x] ` at the start of a paragraph, an item or a numbered item make a task. A closing `**` or `__` makes bold, `*` or `_` italic, and
a backtick code, when the two runs flank as the reader's do: the shortcut
and the reader share one test, so what typing makes, reading keeps. A dead
key arrives with the key that ended it, so one character may follow the
closing run, and it stays after the span. Enter reaches the shortcuts as
a typed newline: three backticks and a language, the whole text of a
paragraph, then Enter, make a code block. The other shortcuts let a newline
pass. A host's
blocks add their own shortcuts, built from `Shortcut.marker`,
`Shortcut.prefix` and the core's edits. The editor tries them first, those
of the later blocks before the others. Then come their `:::` blocks, the
markdown shortcuts and their callouts. A host cannot remove the
markdown shortcuts. A block editor's shortcuts are only its blocks' own.

A backspace right after a shortcut gives back the text as typed, markers
included. The document keeps the one typed before the shortcut, and the
backspace takes it while nothing has changed since, so any shortcut, a
host's too, can be undone this way.

## A block editor

A block editor is the editor over one paragraph, for a host that edits
short texts in place, such as the todos of a plan. It is a mode of the
document and of the view, not a second editor: the same model, the same
input layer, the same composition and selection. A block editor takes no
form and no atom, so the form keys and the formula key change nothing,
`# `, `- ` and `:: ` at its start are text, and so is a reference,
`{{`id`}}`. A paste joins its blocks with a space. Its shortcuts are bold,
italic and code. `Storage.readBlock` and `Storage.writeBlock` carry it as
its markdown alone.

`TiliaEditor.Block` takes `markdown` and gives each edit back through
`onChange` as the whole text, in the canonical form; a text the person
leaves alone is never written. A new `markdown` from the host shows, and
the caret keeps its offset where the text allows, once no composition is
under way. Enter cuts the text where a split would, and gives the host
both halves through `onEnter({before, after})`; the editor stays as it
was, and the host decides. Backspace at the start calls
`onBackspaceAtStart`, and Escape or a blur `onLeave`. Its `ref` focuses
it: `focus("start")`, `focus("end")` or `focus(n)`, where `n` counts the
text as it shows, without its markup.

A block editor has no look of its own. Its root is the element its `tag`
names, `span`, `p`, `li` or `h3`, and a `span` by default. Its block is a
bare `<span>` inside the root, its marks are bare `<strong>`, `<em>`,
`<code>` and `<a>`, and the root's one style, `white-space: pre-wrap`,
keeps typed spaces. The block's own span lets a rebuild replace it whole:
Backspace over the last letter of a mark leaves the browser to remove the
emptied element, and React must not remove it again. An empty block
editor draws a `<br>` so the caret has a line to sit on.

A block editor may sit inside an atom's editor. Each editor's root carries
`data-editor`, and an editor reads and places the selection only where the
nearest root is its own. An atom counts for an editor only when it sits
inside that editor's root, so the inner editor handles its own input and
the outer one leaves it alone. Block ids in the DOM take a prefix per
editor: the one its host gives a section, none by default, and one from
`React.useId` for a block editor.

An editor reads the focus and the selection from the tree its root sits
in, so it works inside a shadow root, as maia draws minidoc's blocks.
There the document's selection and focus point at the shadow host. Chrome
gives a shadow root its own `getSelection()`, and where a tree has none,
the document's serves. Safari gives a shadow root no selection of its
own, and is untested there. Inside a shadow root, Chrome fires
`selectionchange` after an input is read back and before the redraw, so
the view ignores a selection read from a block whose DOM text the model
no longer holds.

## Callouts

A callout sets a few blocks apart and says what they are: a note, a
proposal, a quote, each with an author and a date. A person who edits a
page selects across a callout's edge on the first day, so a callout is no
tree. The section stays one flat list: a callout is a start block, whose
form is `Callout({kind, rest})`, and the blocks after it marked
`inCallout`. A marked block sits in the callout whose start is the nearest
one above it. After every edit a marked block with no start above it is an
ordinary block again, so a deleted start leaves paragraphs, with no rule
of its own.

A start's text is its author, a newline, and its date. A caret in either
field is an offset like any other, and the browser hands the text back as
the model holds it: the view draws the newline as a dot that counts as one
character, as an atom counts as its reference. `rest` keeps what follows
the date as written: a source in angle brackets, a name after a hash, and
`annexe`. A start holds no mark, and a form, a mark, a formula or an embed
does nothing there.

On the port a start is its line, `::: note "Anna" 2026-11-07`, and each
block in the callout is its row behind `> `, or `>` alone when empty. A
row behind `> ` with no start above it is an ordinary block, and an
outside row that starts with `>` takes a backslash. In the notation the
blocks of a callout follow its start up to a line `:::` alone, which is no
block.

`Shortcut.callout(~kinds)` makes a callout from `::: ` and one of the
kinds of the host's blocks, then a space, with the caret in the empty
author and one empty block in the callout. Tab goes from the author to the
date and into the callout, Enter in a field does the same, and Shift-Tab
goes back. The view takes the kinds of the host's blocks with their
labels, draws a frame around a start and its blocks with the label as
chrome no caret enters, and a click on the label chooses another kind. The rules at a callout's edges are the
cards of the Callout group on the Operations page. Enter after the kind makes
the callout too.

A comment is a callout of the kind `comment`: a remark on the text or a
change it proposes, often left by an agent, as
`::: comment "Claude" 2026-11-12`. It goes once it is handled. The core
knows no kind by name: `Edit.removeCallout(doc, ~id)` removes the start
`id` and every block in it, and the caret lands at the start of the block
after it, or at the end of the block before. A kind of the host's blocks
says whether it is `removable`, and the view draws a × at the end of the
head of each such callout. A click on it, or Enter or Space, removes the callout
through the usual act, so undo and the port see one step. A person who may
only read sees no ×.

`Shortcut.colon(~colons)` makes a host's block from `::: ` and one of the
names of its blocks' `colons`. A space after the name makes it at once,
with `::: name` as its first line; Enter after the name and a rest, such
as a title, keeps the rest. The
block is a display of the host's format, whose source closes with `:::`, and
the view opens the host's pane on it. A fence and Enter always make code.

## Code blocks

A code block holds a short program, such as one that tests whether a
cover is finite. It is one block, of form `Code({fence})`, where `fence`
is the opening fence as written: three or more backticks or tildes. Its
text is the language, a newline, and the code, as a callout's start is its
author, a newline, and its date. So the language is a field the caret
enters, and a newline in the code is a character of the text. A code block
holds no mark and no reference, and a form, a mark, a formula or an embed
does nothing there. `Doc.isPlain` is true for a code block and for a
callout's start.

On the port the block is its fence, in one row: the opening fence with
the language, the lines of the code, and the closing fence. The fence
keeps its character and its length. The writer makes it longer only when
a line of the code would close it. A row with no closing fence runs to its
end. In a callout each line of the row is behind `> `. A paragraph that
starts with three backticks or three tildes takes a backslash.

Enter in the code makes a new line with the spaces of the line it leaves.
Enter on a last line of spaces alone, after another line, removes the
line and makes a paragraph under the block, and Cmd-Enter, `Edit.below`,
does the same from any line. Shift-Enter, `Edit.lineBreak`, makes a new
line here too and never leaves the code. Tab writes two spaces, and Shift-Tab removes
up to two at the start of the line; over a range they change every line
it touches. Tab and Enter in the language go to the code, and Shift-Tab
and Backspace at the start of the code go back to it. Nothing joins a
code block from the paragraph after it: Backspace there moves the caret
into the code. A paste into the code is its plain text. The view draws the
block in a `<pre>`, the newline after the language as a separator that
counts as one character, and a line break after an empty last line, which
counts as nothing. The rules at a code block's edges are the cards of the
Code group on the Operations page.

The editor colours no code. A host that does gives the view a `highlight`
function, through `View`, `MarkdownField` or `SectionEditor`. The view calls
it for each code block with the language and the code, and with the
language of the code block directly before it and directly after it. A
neighbour that is not a code block gives no language. So a host can mark
two code blocks in a row as one program in two languages.

The host answers with HTML, with attributes, with both, or with nothing.
The HTML is the code with spans around its words, and its text is the code,
character for character. The attributes go on the `<pre>`. A `class` is
added after the class `code`, and the id stays the editor's. With no
function, or with an answer of nothing, the block draws as it does without a
host.

A view the person may only read draws the HTML in place of the code, so
its page holds the code one time. A view the person edits keeps the code as
plain text, which the caret, the selection and the input read. It draws the
HTML in a layer over that text: a `code__layer` span that is inert, hidden
from a screen reader, and counts as nothing. The layer starts with the
language line, hidden, so it wraps as the code does. The `<pre>` then
carries `data-highlighted`, and the stylesheet makes the plain text
transparent and keeps the caret:

```css
.code { position: relative; }
.code[data-highlighted] { color: transparent; caret-color: var(--bad); }
.code[data-highlighted] .code__language { color: var(--grey); }
.code__layer { position: absolute; inset: 0; padding: inherit; font: inherit; white-space: inherit; overflow-wrap: inherit; tab-size: inherit; color: var(--black); pointer-events: none; }
```

The server and the browser draw the same HTML in both views, so a page
hydrates with no error. A code block draws again when its text, the
language of a neighbour, or the function changes. Keep the same function
between renders, or every code block draws again.

## Tables

A table compares things in rows and columns, such as spaces and whether
each one is compact. It is flat, as a callout is. A table is a header block,
of form `Table({aligns})`, and the blocks after it of form `Row`. Each row is
one block with one id, and belongs to the nearest header above it. `aligns`
holds one alignment for each column.

The text of a header or a row is its cells joined by a newline, as a
callout's start is its author, a newline and its date. So the caret is an
ordinary offset, and left and right cross a cell's edge as any character.
Every row has the header's number of newlines. A cell holds no newline, and
`Runs.normalize` cuts a mark at each one, so no mark crosses two cells. A
cell takes marks and references as a paragraph does.

On the port a table is a GitHub table. The header is one row of two lines,
its titles and its delimiter, and each body row is one line. A bar in a cell
is `\|`, in a code span too. A read pads a short row and cuts a long one, as
GitHub draws them. A line like a row with no header above it is a paragraph,
and a paragraph that starts with a bar takes a backslash.

Tab at the end of a line that starts with a bar makes a table, with a cell
for each title and the caret at the end of the last. After a closing bar it
adds an empty cell. A bar alone, then Tab or a space, makes one cell. Enter
reads the same line, makes the same table, and adds its first row. Backspace
right after gives back the line.

In a table Tab goes to the end of the next cell. From the last cell of a
row it goes to the first cell of the next row. From the last cell of the
last row it adds an empty row. Only from the last cell of the header does it
add a column, where the titles are typed. Shift-Tab goes back the same way,
and stops at the first cell of the table. Enter goes
down the column. From the last cell of a row, the header included, and
from any cell of the last row, it inserts an empty row under that row with
the caret in its first cell. It leaves the table from an empty last row. Up and Down go to the end of the
cell above or below, in the same column. Backspace at the start of a cell goes to the cell before, and nothing
joins. Backspace or Delete in an empty cell removes its column when the
column is empty, or else its row when the row is empty. The header stays. A
delete over a range clears the text and keeps the grid, unless the whole
table is inside the range with both ends outside it. Shift-Enter adds an
empty row under the caret's row, with the caret in its first cell, since a
cell holds no new line in markdown.
Ctrl-Alt-Backspace removes the row, and Ctrl-Alt-Shift-Backspace removes
the column. No key adds a row above or a column beside the caret: an arrow
with Alt or Cmd moves the caret. A drag of a row's grip moves the row among
the rows of its table. The header has no grip, and no other block lands
between two rows.

A click on a row's grip opens a menu: add a row above, add a row below, or
remove the row. A column has a grip too. It sits above the header cell of
the column the mouse last moved over or the caret last went to. A click on
it opens a menu: add a column left, add a column right, or remove the
column. A column's grip never drags. A row's choice acts on the caret's
cell when the caret is in that row, and else on the row's first cell. A
column's choice acts on the caret's row when the caret is in the table, and
else on the row the mouse was over. A new row or column is empty, and the
caret goes into it. One undo takes a
choice back. Escape or a click outside the menu closes it. A click on a
paragraph's grip opens nothing.

A drag with Alt selects cells, not text: a rectangle from the cell where
the drag starts to the cell under the pointer. The selection is still two
points, and its `cells` says that they are opposite corners. Shift+Up and
Shift+Down select cells too, as a spreadsheet does: the anchor's cell
stays, and the focus goes one row up or down in its column.
Shift+Left and Shift+Right are the core's too: the anchor stays, the focus
moves one character, and the edge between two cells or two rows counts as
no character.
Cmd+Shift+Left and Cmd+Shift+Right take the focus to its cell's edge, then
select cells, one column left or right in the focus's row.
`Edit.cellsOf` names the rows and the columns they hold, and every edit
over cells reads it. A selection of cells is never a caret, so an edit
that takes a range first clears the cells: their text goes and the grid
stays. Delete and Backspace do only that, except over whole rows: the
rows go, and a header among them is cleared. Copy writes the cells alone
as a GitHub table, their first row its header, and cut is copy then
delete, as one step. A table pasted in a cell fills the cells from the caret's cell,
to the right and down, its header as a plain row. Rows and columns are
added when it runs past the table's last. Over selected cells, a paste
clears them, then fills from the first of them.

The view starts a drag of cells on a mouse down with Alt in a cell, and
follows the pointer as it does for a whole block. Each selected cell
carries `data-selected`, and the table draws no text highlight while it
holds selected cells. The browser's selection stays on the two points, so
the model and the DOM agree.

The view draws a header and its rows as one `<table>` in the editable root,
each block a `<tr>`. Every cell but the first opens with a mark that draws
nothing and counts as the newline, and an empty cell holds a zero-width
space. So the browser hands a row back as the model holds it. The browser
edits inside one cell, and a break or a deletion at a cell's edge is the
model's. Up and Down, with or without Shift, are the browser's inside a
cell that wraps, until the focus reaches its first or last line. The rules
are the cards of the Table group on the Operations page.

## Undo

Undo is the editor's own, because browser undo breaks across re-renders and
across rows. `History` holds the person's steps for each section, 200 at
most, for the session. A step is the document before an act and after it,
so undo gives back the text and the caret. Typing in one block joins one
step until a space or a punctuation mark ends the word, or the caret moves.
An act that changes no block, atom or use records nothing. A new step
clears what redo holds.

`Typed` holds the history beside the row and the document. `Typed.undo`
goes back through the port's merge: the document after the step is the
base, the displayed section the local, and the document before it the
remote. So an edit that landed from another client after the step stays.
Cmd+Z undoes and Cmd+Shift+Z redoes, and so do the browser's own undo and
redo inputs. The rules are the cards of the Undo group on the Operations
page.

## Testing

The model is pure and is tested with no browser. Seventy cards on the
Operations page are the edits, and ten more scenarios in the Storage group
are the port: a corpus of markdown that round trips to runs and back without
change, with escapes, code spans, delimiters inside them, code spans that
hold backticks, links with brackets
in their text, nested marks, empty lines, the markers CommonMark keeps as
text and the escapes it needs, and the canonicalizations, and two acts
whose `update` is checked whole. Property tests, which would apply
random sequences of edits and check that every mark stays inside its text,
that offsets stay ordered, and that a split followed by a join gives back the
original, are still to write. Cross-block operations run against a plain list
of blocks before any row exists.

The browser runs the same fixtures. The binding's suite loads each
scenario's document into the dev page through a hook, turns each act into
keys, and reads the document back in the notation. An `input` act becomes
the span that changed, selected and typed over. What no key can drive, a
paste or a link, is skipped and says so. So a rule holds in the model and in
Chrome by the same card, and the two cannot drift apart. Safari and Firefox
are still to come.

The hard parts stay hard. Escapes and code spans in the serializer and parser:
a literal asterisk, a bracket inside link text, a mark that must stop at a
code span. Canonical form against diff3 noise. IME composition and Safari
selection quirks.

## Roads not taken

One row per paragraph was the first design. It gives every paragraph an id
in the store, and that is all it gives. Each paragraph would be a node with
stamps, a position and a target for share edges. A pull would descend one
node per paragraph, a share of an exercise would need one edge per member,
and every Enter would be a graph write. The keyed array keeps the id and
drops the node.

A keyed array on the chapter, ordering its sections, would work once the
sequence merge exists. It loses anyway. Adding a section would need `edit`
on the chapter instead of `append`, a reader would receive the ids of
sections they cannot reach, every structural change by anyone would rewrite
one hot row, and a removed section would leave its id behind. Positions on
the child have none of these costs.

A character-level CRDT inside a block buys live co-typing in one paragraph
and nothing else. Its state is opaque, every edit must go through the
library, and a hand-edited file breaks it. Diff3 on a block is enough.

Float positions run out after about fifty inserts in one gap, and a rebalance
rewrites every sibling, which is a stop-the-world batch in a local-first
design. String keys extend instead.

Ids in the packed text would make the file a human edits unclean. Identity
lives in the row. YAML in a text field would make structured data prose. An
embed's placement is a dictionary that merges as fields, and the row's
content is fields of its class.

## Open

Bullet points. Where a list is one paragraph block and where each item is its
own block. The previous answer was to split into blocks past ten items.

## Where it stands

`@epure/editor` exists and is the model described here: the types, runs,
the inline markdown reader, which follows CommonMark and never fails on a
line, and the writer, which escapes only what would pair and fences a
code span as CommonMark does, one backtick longer than the longest run of
backticks inside it, the notation, every edit on the
Operations page, and the port with its two crossings. Besides the forms of
callouts, code and tables, blocks have eight forms, prose, heading, item,
task, numbered item, display, rule and the definition of a footnote, and a
section holds its atoms beside its blocks,
each named by a reference. An atom carries a placement,
a JSON object the view owns and the core never reads; `embed` adds an atom
in a display block, and `place` replaces its placement. The core holds the current
row and the displayed document, and reads the typed text as what the
document holds that the row does not. An act that keeps the block list
leaves the save to the host; any other act saves at once. A row that lands
goes through the port's `merge` with the row and the displayed section, and
the answer is displayed. Shortcuts turn typed markdown, or a host's own
markers, into the edit they stand for. `Identity.read` reads lines that
hold no ids back into a section, with the ids of the base blocks they
were. A block editor's document holds one paragraph, with no form. It
takes no new reference: its atoms are the ones its line reads. A callout is a start block and the blocks marked as in it, and
a removable one, such as a comment, goes whole in one edit. A
code block is one block that holds its language and its code. A table is a
header block and its rows, each a block whose cells a newline parts.
`Edit.drop` carries a block, the blocks of a selection or a whole callout
to a place above or below another block, and a row among the rows of its
table. A
drag with Alt selects a rectangle of cells, which an edit clears, copies
and pastes over, and a pasted table fills cells from the caret's.
`Page` reads a markdown file into a section and writes it back, and minidoc's
page editor uses it. A file keeps its atoms: an inline atom is written as
`{{`format value`}}` or in a notation the host adds, a block atom in its block
notation, and a read over the section it was written from keeps the ids. The
clipboard does not write a notation yet. `Frontmatter` reads and writes the
frontmatter that `Page` keeps, through an encoder the host injects. It knows
the fences and no format, and the core holds a JSON encoder. `Merger` is the
default three-way merge of a section, so no host writes one: blocks, atoms
and uses merge by key, and a text merges word by word. A display and a rule
are whole blocks, which a selection holds whole, and a caret in a rule holds
it. Three dashes and Enter make a rule. `Page` reads a line of three or more
`-`, `*` or `_` as a rule, and writes a new one `---`, or `***` on the first
line of a file with no frontmatter. It writes a paragraph with no space
before it. Each blank line past the one that parts two blocks reads as
an empty paragraph, and an empty paragraph writes one blank line. Each
numbered item holds its number, and every edit renumbers the items under
the first of its list. `Blocks` merges the blocks of several packages, and
`Page.read` and the clipboard take them. A footnote's definition is a form
with its label, `[^label]: ` on the port, typed or read from a file with
its indented lines. A reference, `[^label]`, stays text. Nine hundred and
fifty-two scenarios pass with no browser.

`@tilia/editor` exists as an experiment in this workspace, to move to tilia's
own once its shape has settled. It renders one section, headings and lists
included, splits input by type between the browser and the model, rebuilds
the block the browser touched, keeps the model's selection level with the
DOM's, draws each atom through the rule the host gives for its format, and
hands a pasted file to the host and embeds the atom it returns. A rule
parses its value with a function the app gives, and an atom whose value
it refuses draws as invalid. `Placement` reads the float, the width and
the rotation, and keeps the keys it does not know. It holds each atom as
one tilia object, written in place. A rule is data and view: the view's
drawing, editor and pane are React components, mounted with their props,
so a landed row hands an editor its new value and the editor keeps its
focus. A section the person may only read cannot be typed in and draws
every atom. Where the person may edit, an editor stays drawn in place of
the drawing, and an input, a paste, a key or a mouse down inside it is the
rule's. A click selects an atom in a sentence and shows its pane, in the
host's slot or under the atom. A first click on a display selects it
whole, and a second click or a double click shows its pane. A click on a
rule selects it, and the host's CSS draws its line. A pasted atom shows no
pane. A caret in a link shows the link's card, in the host's slot or under
the link, with the address, Open, Edit and Remove. A click on a link puts
the caret in it, so the click shows the card; ⌘-click is gone. Open gives
the address to the host's `onFollow`, or with none opens an address on the
same site in the same tab and any other in a new tab. Escape closes the
card. A person who may only read follows a link with a click and sees no
card. A person
who may only read sees the pane on one click. The image rule's pane is a placement widget: it floats the
image left or right, sets its width from four sizes or its own, and
replaces it with a file through the host. The host gives the image of each
row. It acts through the core's typed text: an act that keeps the block
list waits for the host's save, and a landed row goes through the core's
landing.
A conflicted section draws a pill. Clicking it shows Before and Your edit
above each entry that differs, read-only and drawn as the editor draws
the entry, with "removed" where a version lacks it, markers where two
versions are equal, a merge button where the host's merge offers a value,
and prev, next and Done for several conflicts. A version's atom draws
with `render`, and a click on it shows its pane with no change. A rule's
data may merge its value. `Conflict.atom` merges an atom as radif merges
its compound, over the rules, and `Merge` holds the placement merge beside
the core's merges. `Markdown` is the engine of a markdown text, with no
React: the text, the pause, the flush and the frontmatter, which it exposes
as a tilia object read through an encoder, YAML by default. A change to the
frontmatter is an edit, and a YAML write changes only the bytes of the
changed value. `MarkdownField` draws its own engine or one the host made,
and shows `FrontFields` above the text: one field for each key, by the kind
of its value. A text is a line of markdown in a `Block`, so it can hold
inline math. A list of texts is a list of `Block`s: Enter adds an item, and
Backspace removes an empty item or joins an item to the one before. A
changed item writes only its bytes, and an added or removed item writes the
list again in its form. Any other list, and a map, show as their YAML,
read-only. `Block` edits one paragraph for a host's short
texts, with no look of its own and the root element the host names, and
may sit inside an atom's editor. It reads and writes its line with
`Page.readLine` and `Page.writeLine`, so the host's blocks give it inline
atoms and the rules that draw them. A callout of a kind the host names
removable draws a × that removes it. A drag with Alt over a table selects
cells and draws them as selected. A grip in the margin drags a block, a
selection, a callout or a row to a new place, with a mouse, a pen or a
finger. A click on the grip of a row or a column opens a menu that adds
or removes a row or a column. A host gives the view a list of blocks,
each with its rules, and `View.prepare` keeps them merged. The view
numbers footnotes by their first reference, in one tilia object, and draws
a reference as its number and a definition with its number and a link
back. A host's blocks may name a prefix that marks a code span. A
reference and the prefix of a marked code span draw folded while no caret
touches them. Three hundred and fifty-three scenarios of its own pass in
jsdom. The Demo page of this site is that editor over the
page itself, with what the port received under it and a simulated
collaborator whose rows land through the core. Five hundred and two runs
pass in Chrome through the same fixtures. A block
editor's run twice, on a plan of block editors the dev page mounts at
`/?block`, and again inside a shadow root at `/?block&shadow`. Ninety-seven are skipped
because no key drives them, or because they name shortcuts the dev page
does not hold. Three fail: the host's `:::` blocks, whose shortcut the dev
page does not hold. Composition is wired
and untested, and Safari and Firefox are untouched.

`@radif/editor` binds images to radif, and holds a croquis. It stores a
section as radif's compounds: blocks, atoms whose placement is in radif's
own format `placement`, and uses. A pasted image is a standing `Image` row
under the document, described `paste01`,
`paste02` and on. It goes out in one push with its section. The binding
keeps one image for each row an atom's `src` use names, and follows
radif's transfers: an upload draws over the file, a download draws a ring
in a placeholder of the image's size. A file pasted before a reload
uploads after it, and a stored or read image comes from radif's cache.
`Sections` opens a section over a client: the port, the save after a
pause, the landed rows and the conflicts radif keeps. A save writes over
the record the text was typed on, so radif merges what landed since. A
block's merge button runs radif's `Merge.prose`, an atom's runs the
rules, and Done resolves the conflicts. The client gets a merge for each
format whose rule has one, and the placement's, so a formula changed on
different words, or a placement changed in different fields, merges as it
lands. Forty-four scenarios pass against a real `radif dev`. In the croquis, the
founder makes a Document with one Section attached to it, and offers the
Document at `edit`. A member joins through the Domain's link with a
sign-in code, accepts the offer, and reads the Section back along
`attached.parents` through `@radif/tilia`. An edit or an image one of them
pastes reaches the other in Chrome. Nothing on the rows
and reach pages is built.

`@epure/pen` is an ink surface for the iPad, under the namespace `Pen`.
The pen writes, one finger selects, drags or scrolls, two fingers pan and zoom,
and a palm is ignored. `Ink` fits a window of points behind the pen,
`Gesture` reads the pointers, `Pad` holds the strokes and the settings,
and `Case` replays a recording. `ScribbleView` draws the pad as one SVG; a
host hears its raw events and adds its own signs and settings rows. The
playground holds the pad page, the recorder, the event log and the lab,
and is not published. Thirty-two scenarios pass with no browser, and five
recordings of real handwriting are the ink's test data. The Ink lab page
of this site replays them.
`@radif/db` merges a record field by field, a prose word by word, a list
entry by entry with its moves, a custom value by the app's merge for its
format, and keeps a conflict as three rows on the device.

| Stage | State |
| --- | --- |
| Inline model, edits, round-trip corpus | done; property tests to write |
| Block list: split, join, move, drop, delete across, paste | done; a grip drags blocks and rows |
| One section in React: input, rebuild, selection | done in Chrome |
| Across blocks: selection, delete, typed text | done; a display is selected whole; block-selection mode planned |
| Copy and paste | done: markdown both ways; reading `text/html` to come |
| Undo | done: 200 steps for each section, through the merge |
| Block forms: headings, items, numbered items and tasks | done; a click on the box ticks a task |
| Callouts: a start and its blocks, edited in place | done; a removable kind, such as a comment, goes on a click of its × |
| Code blocks: the language and the code, edited in place | done; a host colours them through `highlight` |
| Tables: a header and its rows, edited in place | done in the core and in Chrome; cells selected with Alt, cleared, copied and pasted over; rows and columns added and removed from a grip's menu; a file's table still reads as an atom until minidoc hands it over |
| Shortcuts: typed markdown and a host's own | done; links and math to come |
| A block editor: one paragraph for a host's short texts | done, and inside an atom's editor |
| Formulas and embeds | formulas done; the placement, `embed` and `place` done; rules as data and view, with editors in place and panes, done; images bound to radif, with upload and download progress, and placed by a widget |
| Typed text and a landed row | done in the core and the view |
| The frontmatter: read and written through an encoder, edited in fields | done in the core and the view: texts as lines of markdown, lists of texts as lists of lines; not yet in minidoc's page editor |
| Conflicts: three versions, merge buttons, Done | done for blocks and atoms; a proposed draft to show the same way |
| Radif: text diff3, the sequence merge, rows through the port | prose diff3, the sequence merge, rows through the port, and atoms merged by their rule's data done |

## Order of work

The order follows the difficulty. Row work is easy: positions, the `parents`
relation with its metadata, diff3 on a text field, the sorted hop back. Edits
inside a block are medium and need very good functional testing. Cross-block
work is medium: one selection watcher, fixed attributes per block, one
callback that updates only what changed. Copy and paste is medium hard,
because it is many block updates and row inserts in one batch. Inline edits
with marks are hard, because editing inside a text block while honouring
links, bold, italic and the rest is not trivial.

```flow The stages, in order
inline model | edits, the round-trip corpus and the property tests
block list | split, join, move, delete across, the paste result
one section in React | beforeinput, composition, selection restore
across blocks | cross-block selection and block-selection mode
copy and paste | both clipboard formats, the paste batch
undo | the stack of inverse edits
block forms | headings and items, then formulas and embeds through an injected component
radif | the keyed array, its sequence merge, rows bound through the port
```
