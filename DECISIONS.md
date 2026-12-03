# Decisions

Append-only, at the end, and never edited. An entry is an account of a moment,
not a description of the system, which is why it cannot go stale. To reverse a
decision, append a new entry naming the one it supersedes.

An entry gives the date, the choice, the alternative refused, and what the
choice costs, when there is a real cost. If it cannot name an alternative, it
is not a decision: leave it out. Keep it short. The reader is as smart as the
writer. What the editor is lives on the design page; what it refused lives
here.

## 2026-09-26 — An entry is stored, and a reference names it

A block holds `{{id}}` under a mark of its own, and the source lives in a
dictionary beside the blocks, one type and one text per entry. Every type
the host adds is one entry in a registry, and the parser never changes.

Refused: a table of verbatim spans in the text, each with an open and a
close, so that `$…$` and a music notation would be rows of one table. Every
new notation would have been a parser change, and a source in the line is
what the browser must not edit.

Costs a file its ids for a type with no inline form, unpack a diff to match a
dollar span back to its entry, and paste the entries it must carry along.

## 2026-09-26 — Display is a block form

A display holds one reference alone and draws it as a block. The type is
the same inline and on its own line, and the renderer takes the place as a
flag.

Refused: a `displaymath` type. The source is the same, and a person moves a
formula out of a sentence without changing what it is.

Refused: the rule that a reference alone in its block draws as a display.
An item or a one-word answer holding only a formula would have had no way
out, and the port could not tell the two apart.

Costs a form that constrains its content, and a settle step after every
edit that turns a display back into prose when its atom is no longer alone.

## 2026-09-26 — The type rides on the first line of an entry's text on the port

An entry crosses the port as an id and one string, the type on the first
line and the source after, and the core splits and joins them, the way it
reads a block's form off its prefix. The host stores strings and never reads
a type.

Refused: a third field on every list entry in lapa, for the sake of one.

Refused: the host reading the first line. The block side spared the host
its prefixes, and an entry should cost it no more.

Costs a conflict marker that may land on the type line, which the renderer
then shows as the error atom, and a type the host cannot index.

## 2026-09-26 — The box's caret is the model's; a widget's state is the view's

The document carries which entry is being edited and where its caret sits.
The box under an atom is that state drawn, so the arrows into and out of it
are cards. A type's own widget is opened and placed by the view, and only
its edits reach the model.

Refused: the box as view state alone, which no card could say.

Costs the document a field, every act that places a selection its closing
of the box, and the notation a pipe inside an entry's text.

## 2026-09-26 — The type says what the arrows do at an atom, by its widget

A type with `render` alone enters the editor's box: right before the atom
opens it at the start of the source, left after it at the end, and the edges
of the source leave it. A type with a widget is skipped whole. `enter: false`
skips and opens nothing.

Refused: always skipping, with a click as the only way in. A formula in a
sentence is typed through, not clicked.

Refused: an `enter` flag with no widget slot, which would have forced every
type that does not enter to be read-only.

Costs the core a predicate for the arrows, since it knows no type.

## 2026-09-26 — Paste copies an entry under a new id for every reference

A pasted reference to an entry the section holds is rewritten to a fresh
copy of it. A reference to an entry the section does not hold stays as it
is.

Refused: two references sharing one entry. Editing one would edit both, and
nobody who copied a formula expects that.

Costs paste one minted id per reference, and a section identical entries.

## 2026-09-26 — A zero-width space stands on each side of an atom

Chrome holds no caret beside a non-editable element at the edge of a block
unless a text node stands there. The view writes one on each side of every
atom, and the browser bindings count it as nothing.

Refused: no scaffolding. The caret was lost after a display and before an
atom that opens a block, and the model's selection could not be placed.

Costs the bindings a character to skip in every count, and the page's rule
that a paragraph holds exactly its text one exception.

## 2026-09-26 — The docs transform reads a fixture by name

Minidoc renders a `file` var as a template before its transform sees it, so
the double braces of a reference in a fixture read as its variables. Every
operations group is a `value` naming the fixture, and the transform reads
the file itself.

Refused: escaping the braces inside the fixtures. They are the contract, and
nothing in them is written for the site.

Costs the site config a name in place of a path, and a build error that
names the transform rather than the file.

## 2026-09-26 — The second field of a section is `atoms`

Supersedes the word entry in "An entry is stored, and a reference names it",
above; the rule itself stands. An atom is the stored type and text, and the
piece drawn from them, the way a block is the stored line and the drawn
paragraph. The fields of a section are `blocks` and `atoms`.

Refused: `entries`. Lapa names every element of a many-field an entry, so a
block is an entry and the second field was a list of entries, and every
sentence about the binding had to say which one it meant.

Costs the design page one noun less between a source and its rendering,
which the words "text" and "draws" now carry.

## 2026-09-27 — An arrival merges through the port, at arrival

A row that lands meets text the store has never seen: the keys typed since
the last save. The core hands the host's `merge` three sections, the row it
last took, that row with the typed text over it, and the row that landed,
and displays the answer. Lapa's own merge runs at the pull, over two saved
rows, and the two never meet the same edit: offline nothing lands, online
the outbox is empty.

Refused: a merge coded in the core. It would carry diff3 and run against
another base than lapa's. Refused: a merge at save time with the base on
the port. It hides the other author's words for the whole pause and changes
`update`'s shape.

Costs every host one `merge`, even a host that never lands a row, which
answers the remote.

## 2026-09-27 — Typed text is a read, not a value

The editor holds the current row and the displayed document. The typed
text is what the document holds that the row does not, in the document's
order. A save writes the document and makes it the row; a landed row
becomes the row and the merge's answer becomes the document.

Refused: a dictionary of typed text keyed by id, with a list of ids for the
order. The document already holds both, and the dictionary was a second
copy to keep level.

Costs a write of the document and a comparison against the row on every
read of the typed text.

## 2026-09-27 — Save timing follows the resulting block list

An act whose result keeps the same ids in the same order is typing, and
the host decides when to save it. Any other result saves at once: a join,
a split, a move, a removal, a paste of several lines. The word is `typed`;
a draft is lapa's, a stored row with the Draft facet.

Refused: a save on every act. A keystroke is not a save, and `@tilia/query`
and lapa both model an explicit write. Refused: naming the acts that save.
A paste saves or not by its shape.

Costs the host one call, `save`, and the tilia binding a way to expose it.

## 2026-09-30 — An atom carries a param the core never reads

An atom is `{id, text, param}`, and the param is a required dictionary of
texts that the app owns. The core stores it, compares it, writes it through
the port and copies it on paste. It never reads a key. `place` replaces it
whole and keeps the block list, so it waits for the host's save.

Refused: the param inside the text, as a line after the type. A text merges
whole, so a reader who resizes an image would conflict with one who changes
it. Refused: the param in a table the host keeps. A save dropped it, a paste
lost it, and a resize was neither typed nor merged. Refused: an optional
`param?`. Absent and empty would be two forms of one value.

Costs every atom an empty dictionary, and every fixture atom with a param
the `{text, param}` form.

## 2026-09-30 — `embed` places a new atom in a display block

`embed` takes an atom id and a block id that the caller mints. An empty
paragraph becomes the display block and keeps its id. Any other block stays
whole, and the new display block goes after it.

Refused: `embed` as `split`, `insert` and `display` in a row. A split cuts
the sentence at the caret, and an empty paragraph would take a new block
instead of becoming one.

Costs the caller two ids, and the browser suite skips the card: no key
puts a file on the clipboard.

## 2026-10-04 — The view holds each atom as one stable object

`Live.sync` writes every new document into the same tilia objects: one
for each atom id, with its rule, its text and its param. The param object
is merged key by key. A resize then reaches only the renderer, and a
replaced image can change in place with a CSS transition.

Refused: new atom objects from each document. Every act would draw every
atom again, and a renderer could not tell a moved image from a new one.
Refused: live state in a React hook. A rebuilt block remounts its atoms,
and the state would be lost.

Costs a merge after every act, and identity that holds only for what the
view writes. Tilia hands out a new wrapper for a live value whose observer
left and came back, so an image's live state is equal, not identical,
after its atom draws again.

## 2026-10-04 — A loader is the setup of a tilia source

A rule's live atom is `source(first(atom), (previous, set) =>
loader(atom, previous, set))`. Tilia runs the loader again when a value it
read changes: the atom's text, or the record and the bytes it reads from
the binding. It receives the previous live atom, so an image keeps the old
one on screen until the new one is ready.

Refused: one loader call for each id, with the loader's own `observe` on
the text. Each loader would track its own reads and return a stop for the
editor to keep. Refused: a loader that takes the text alone. It could not
keep the previous image, and a new text would blink.

Costs a loader that answers late a check that the text it started from is
still the atom's text.

## 2026-10-04 — An atom names its rule

The host hands the view a dict of rules, and an atom names its rule on
the first line of its text. A rule decodes the param, gives a first value,
loads, draws and, optionally, edits. A rule without an editor enters the
box. The core's `type_` keeps its name for now.

Refused: `spec` with `render`, `enter` and `widget`. Three ways to say what
a click does, and no place for a loader or a param.

## 2026-10-06 — A pasted image keeps its file as its source

The object URL of a pasted file is the image's `src` from the paste until
the image leaves the section. The upload landing does not change it.

Refused: swapping to the stored bytes at `Ready`. Radif reads an object
with the customer key in its headers, so a stored image is an in-memory
blob of the same bytes. The swap would change the source, and the image
would blink.

Costs one object URL per pasted image, held while it stays in the section.

## 2026-10-06 — The image loader follows radif's transfers

The loader follows `client.transfers` for the bytes its row names, and
sets the image from each message. Radif says the way on each message,
`Upload(_)` or `Download(_)`, so an upload maps to `Uploading` and a
download to `Downloading`. A blob that radif answers before its first
message draws nothing yet, since it may come from the cache.

Refused: guessing the way in the binding from the first message. Radif
said `Offline` for both ways, so radif now splits its states. Refused: the
follow in the rule. `@tilia/editor` would learn about transfers, and the
demo has none.

Costs a follow per atom, cancelled on each run of the loader and when the
atom leaves.

## 2026-10-06 — An upload draws over the file, a download in the placeholder

An image this device uploads draws its file, with a line at its bottom
right saying how far the upload has gone or what it waits for. An image
on its way down draws a placeholder of its size, with a ring at its
center. A stored image draws nothing over it.

Refused: one overlay for both ways. A downloaded image would carry a mark
it does not need once ready, and the placeholder already holds the space.

## 2026-10-07 — The croquis draws its ports once and keeps them

The first `pnpm dev` draws two free ports, one for the page and one for
`radif dev`, and saves them in `packages/radif/.ports.json`. Every later
launch reads them back, as minidoc keeps its port.

Refused: 8080 and 8081 fixed in the code. Another project on 8080 took the
croquis's links without an error.

Costs: the address differs from one machine to the next. A port held by
another program stops the launch until it is freed or the file is deleted.

## 2026-10-07 — Replacing an image makes a new row

The placement widget's Replace hands the chosen file to the host's
`paste`, and the atom's text becomes the new row's id. The param stays, so
the float and the width carry over.

Refused: writing the new bytes into the row the atom already names. That row
may be shown elsewhere, and its upload, its size and its draft state would
all need a second path beside the paste's.

Costs: the old row stays under the document, named by no atom.

## 2026-10-16 — Radif flags a conflict, and the UI shows three versions

Radif detects a conflict, breaks the save (radif's D19), and keeps three
rows on the device, the original, the person's edit and the remote row,
until the app resolves or discards them. The only merge it exports is a
prose's, which answers a merged text or a clash; the UI compares every
other value itself. The editor shows a conflicted
section as it stands, and only the person changes it. Clicking the pill
shows Before and Your edit above each entry that differs, read-only, with
"removed" where a version lacks the entry and a merge button where radif's
merge answers a value. Only Done ends the conflicts; saving does not. The
same view can show a proposed draft. This replaces the git markers that
the merge wrote into the text, and the cost in the decision of 2026-09-26
of a marker on the type line.

Refused: git markers in the text. They break the inline model, a reader
sees them as text, and they reach the wire as content.

Refused: a merged view, and any merge written into the section without a
click. The section would change under the person, and "mine" and
"theirs" confuse. Three plain versions, and a merge the person asks for,
read clearly.

Refused: radif listing where the rows clashed. Which merge suits a field
depends on how a UI shows it, a form or a section, so the UI calls the
merge itself.

Refused: a conflict on the Section row, or a draft per conflict, to keep
it. The row reaches everyone, and a draft is for sharing a conflict, which
can come later. Radif keeps it on the device, beside the outbox.

Refused: conflicts in the core's `Section.t`. Only the binding and the
view need to know.

Refused: the versions in fixed floaters outside the editable root, with a
margin measured to make room. The panels sit in the flow, inside the root,
and `contentEditable=false`: the input layer reads only the focused
block's element, a selection outside a block element maps to no point, and
the view handles no copy. A version's elements take no `block-` id and no
`data-ref`, so nothing that looks up the section finds them.

Refused: a save over the live record when text was typed before a row
landed. It would write over the other person's words with no conflict.
The binding keeps a copy of the record the first unsaved change was typed
on, and writes over it, so radif merges what landed since.

Costs a version panel above every entry that differs, and a merge the UI
runs again for each entry. It also costs an edit typed before a row lands
that radif must merge like any other local edit.
## 2026-10-28 — An atom crosses the port as its format, value and param

An atom crosses the port as its id, its format, a JSON value and its param.
A rule is found by the atom's format. An editor accepts every format: a
format with no rule draws as missing, and its value passes through a save
unchanged. This supersedes the entry of 2026-09-26 on the type line.

Refused: the format on the first line of a string. Radif stores the format
and the value apart, as one custom value, so the line would be split and
joined on every read and write.

Costs a box that edits only a value that is a JSON string.

## 2026-10-28 — An atom names its rows through uses, keyed by slot

An atom holds no row id. A section's uses list each row an atom shows,
under the key `<atom id>.<slot>`. A rule's widget knows its own slot names,
and reads and writes its uses by key. The binding writes the uses from the
atoms on each save, and drops every `p.*` use once the section no longer
holds `p`. The core keeps a use whose atom is gone.

Refused: the uses inside each atom on the port. The port carries an atom as
its format, value and param, and radif keeps the uses as a field of the
section.

Refused: the core dropping a use with its atom. Undo will find the atom and
its uses waiting, as an embed finds its row.

Costs a use that stays in the core after its atom goes, until the next
save. The same row may stand under two keys.

## 2026-10-28 — A pasted image is a standing row

A pasted image is a standing `Image` row under the document, described
`paste01`, `paste02` and on. Its bytes are written once.

Refused: a draft row per pasted image. A standing section would name a
draft, and radif lets no standing row reference a draft.

Costs an image row that stays when its atom is deleted, until a sweep
clears it.

## 2026-11-05 — The placement is a JSON object the view owns

An atom's placement replaces its param. It is a JSON object, the same for
every format: a float, a width and a rotation. `@tilia/editor` reads the
keys it knows and keeps the others, and the core stores it unread. Radif
stores it as a custom value in its own format `placement`. This
supersedes the entry of 2026-09-30 on the param.

Refused: a dictionary of texts. A rotation is a number, and a placement
another app wrote with a number would be lost on the next save.

Refused: a placement for each rule. A score floats as an image does.

Refused: a namespaced name, such as `com.midasum.editor/placement`.
Radif's own pages spell the placement as radif's format.

Costs a change to `Placement` for any new way to place an atom.

## 2026-11-05 — A rule parses its value with a function the app gives

A rule is `parse` and `encode` beside `first`, `loader`, `render` and
`editor`, and everything after the parse is typed. A value its rule
refuses draws as invalid, opens nothing, and is saved as it came. unicum
parses with its Sury schemas, in one line per kind.

Refused: Sury schemas in the rule's type. Every app of the editor would
take Sury, and Sury compiles with `new Function`, which a strict CSP
forbids.

Refused: a codec of the param on each rule. The placement is the view's,
and a rule reads its value only.

Costs a parse on every draw, so that tilia tracks the value read.

## 2026-11-05 — A rule's types hide in closures

`Rule.make` returns `{hold, parses, editable}`. `hold` gives each atom a
`held`: its draw, its editor and its leave, closures over the typed live
atom and its tilia source. `Live` keeps one `held` per atom id. No
`Obj.magic` and no `unknown` remain in `Rule` or `Live`. Without a loader,
the live atom is `first` of the current value. The atoms session of
2026-10-28 left this cast-free rule for later.

Refused: the live atom as `unknown`, cast back in each call. A wrong rule
for a format would read a live atom of another type with no error.

Costs a test world that records each live atom as it is given, since no
step can read one out of a `held`.

## 2026-11-05 — The reader follows CommonMark

`Inline.read` pairs a run of `*` or `_` by the characters on each side,
as CommonMark does, resolves a link only when its href follows, and opens
a code span only when a run of the same length closes it. A marker that
pairs with nothing is text, so the reader never fails on a line. In the
notation, an empty pair around a marker, `**|**`, is a caret's pending
mark, which CommonMark would leave as text.

Refused: the one-pass reader, which panicked on `d_X`, `[x]` and an
unclosed backtick, and read `*open*` as text. Refused: a CommonMark
library in the core. The core depends on nothing, and the notation's
markers carry the marks around them.

Costs a hand-written `**Open ** sets` its bold: CommonMark reads it as
text, and so does the editor now.

## 2026-11-05 — The writer escapes by asking the reader

`Inline.write` writes every literal delimiter bare, reads its output
back, and gives a backslash to each one the reader took as markup, and so
to both ends of a pair. It repeats until the reader takes none. An italic
touched by a letter or a digit writes `*`, since CommonMark lets only `*`
open and close inside a word.

Refused: a backslash on every delimiter. maia's notes filled with
`\[x\]` and `\*` after each save. Refused: a fixed list of characters with
their neighbours. CommonMark's flanking depends on the whole line.

Costs a write about two reads, and an italic two spellings by its place.

## 2026-11-05 — Markdown typed in a block applies itself, through shortcuts

A shortcut is a pure function in the core: it takes the document before an
input and after it, the block, what was inserted and the caret, and
answers a new document or nothing. After an input that inserted text at a
caret, the core tries the host's shortcuts in order, and the first that
answers wins. Without a list, the list is `Shortcut.markdown`: headings,
items, bold, italic and code. A host adds its own, such as a formula or a
score. This reverses the line in the design that said the editor has no
markdown input rules: they run on the text after composition, never on a
key, so a dead key and a typed marker arrive the same.

Refused: rules on keys, in `beforeinput`. A dead key, an IME and an
autocorrect would each need their own case. Refused: a table of
patterns. CommonMark's flanking needs the line around the marker, and a
host's shortcut may embed an atom, which only a function can do.
Refused: several shortcuts on one input, which would make the backspace
more than one step.

Costs a shortcut on every typed character, and markers that a host must
undo with a backspace when it meant them as text.

## 2026-11-05 — The document keeps the text typed before its last shortcut

`Doc.t` holds an optional `shortcut`: the document typed and the one the
shortcut made. A backspace gives back the typed one while the blocks,
atoms and selection are still those the shortcut made. Any other act
changes one of them, so no act has to forget the shortcut.

Refused: the memory in the view. The core's cards could not check it, and
every host would keep it again.

Costs a document that carries the one before its last shortcut until the
next input.

## 2026-11-06 — A text with no ids reads back against a base

`Identity.read` takes the section the host last wrote or read, and the
lines of a text a person or an agent edited. Each line is one block. A
diff of whole lines matches equal blocks first, anchored on lines found
once on each side. Within each gap, base blocks and new blocks pair in
order by likeness. What is left pairs across gaps as moves. Likeness is
the words two blocks share in order, over the words of the longer block,
and a pair needs one half. A tie goes to the earlier block. Every other
block takes a minted id. The host then merges three sections with ids.

Refused: an id in each line of the file. The file is what a person and an
agent read, and an agent can copy, drop or invent an id, so the read would
still be needed. Refused: an id by position. A line inserted above shifts
every id below it, and the merge then doubles words and removes the wrong
block. Refused: likeness by characters. Prose merges by words. Refused:
one best matching over all blocks with no order. Most edits keep the
order, and the order breaks ties.

Costs a block that loses its id when an edit keeps less than half of its
words, and a block split in three parts with no part holding half of it.
The merge then sees one block removed and new ones added.

## 2026-11-06 — A closing marker may come with one key after it

A dead key, such as the backtick on US International, arrives with the
key that ended it, in one input. A closing run may end before the last
character of the insertion. That character stays after the span.

Refused: a case for composition in the view. The shortcuts see every
input alike, as the decision of 2026-11-05 says.

Costs nothing on a plain keyboard: a marker typed alone ends the
insertion.

## 2026-11-06 — A rule may edit its atom in place

A rule sets `inPlace` to draw its editor where its atom draws, in the
text, instead of in a floater under it. The atom's element keeps its
`data-ref`, and an event whose target lies inside an atom is the rule's:
the root reads nothing back, deletes nothing and moves no caret for it. A
mouse down inside an atom open in place is not prevented. Escape inside
it, the rule's close, or a mouse down in the text outside it closes it.

Refused: an `onChange` on `render`. Every rule would carry editing in its
drawing. Refused: stopping propagation inside the rule's editor. React
handles events at its root, so the editor's own handlers would stop too.
Refused: a guard on `selectionchange`. A DOM position inside an atom maps
to the atom's end, where opening it put the model's caret, so a selection
in the atom moves nothing.

Costs a rule whose editor takes a first click to draw and a second to
focus a field, unless the editor focuses itself.


## 2026-11-06 — A rule is data and view, and its editor stays drawn

This replaces the decision above on editing in place. A rule has two
parts. `data` parses and encodes the value, with no React in it, so a
merge can sit beside them. `view` has `render`, an optional `editor` and
an optional `pane`, each a React component that the view mounts with its
props. Where the person may edit the section, the editor draws in place
of the drawing and stays drawn, with no click. `onLeave` gives the caret
back after the atom. A click selects an atom and shows its pane, in the
host's `paneAt` or under the atom. A section the person may only read
draws every atom with `render`, and a pane gets no `onChange`. The live
atom left the rule: the host gives the image of a row, one for each row,
held by the drawings that show it.

Refused: an optional `onChange` on `render`. It says what a missing
editor already says, and every rule would carry editing in its drawing.
Refused: a live atom for each atom, kept by the binding. A row is what
loads, and two atoms that show one row would load it twice. Refused:
releasing an image when a save drops its use. An atom deleted and not yet
saved would keep its file. Refused: the view handling Escape for every
editor. An editor may need Escape for itself.

Costs a binding that counts holders and waits one tick before it lets a
row go, so that an atom drawn again does not load its image again.


## 2026-11-06 — A rule's data merges its value, and an atom merges as radif's compound

A rule's `data` may give `merge`, over the rule's own type, answering a
merged value or a conflict. A value the rule refuses conflicts. Tilia
merges a placement field by field. `Conflict.atom` merges an atom over
the rules exactly as radif merges its compound: a part both sides changed
goes to its merge, a part one side changed is taken only when it is the
one part that differs, and the uses merge by key. The binding gives radif
the same merges by format, only for rules that have one, and the
placement's. The merge button applies what radif would have merged for
one entry, never more.

Refused: radif merging a compound part by part. A compound's parts belong
together, as a price and its currency do. Refused: a button that merges
an atom part by part. A merge that could be made should be made by radif
as the row lands, and one radif refuses should not come back as a click.
Refused: registering every format with a merge that always conflicts.
Radif would then take a one-sided change to a part that tilia calls not
mergeable. Refused: a merge that needs the view. Radif's client is made
before any view, so the merge comes from data alone.

Costs a conflict when one person fixes a formula and another moves it,
though the two do not depend on each other. Only the app knows that, and
it has no way yet to say so to radif.

## 2026-11-06 — A line is a mode of the document and of the view

A host that edits short texts in place, such as maia's plan through
@minidoc/live, gets `TiliaEditor.Line`: one paragraph of inline markdown,
edited as the notes edit theirs. `Doc.t` holds `line?: bool`, and in a line
`Edit.form`, `insert` and `embed` change nothing and `paste` joins its
blocks with a space. `Inline` reads and writes with `~references=false`,
so `{{id}}` is text. `View` takes `~line` with the host's callbacks and
draws a bare `<span>`. Enter gives the host the two halves the split
makes, and the line stays as it was: the host decides.

Refused: a separate component with its own input layer. It would hold a
second copy of `beforeinput`, composition, selection sync and shortcuts,
and the two copies would drift. Refused too: a separate fixture for a
line's markdown. The line runs on the same reader and writer as every
block, so its examples join `Storage.yaml` and the operation fixtures with
`line: true`, and the browser suite runs them.

An editor inside an atom owns its own input and selection. An atom counts
for an editor only inside its root, and an editor reads the selection only
where the nearest `data-editor` is its own. Block ids in the DOM take a
prefix per editor.

Costs a `line` branch in `View` and in four `Edit` functions. A line's
operation example checks also that no reference and no form is left,
since a line writes neither and the notation alone would not show them.

## 2026-11-06 — An editor reads the focus and the selection from its own tree

maia draws minidoc's blocks inside a shadow root, and there a line took no
input: Chrome points the document's selection and focus at the shadow
host, so the view never saw its own caret. `Browser.selectionIn(root)` and
`Browser.activeIn(root)` read from `root.getRootNode()`: a shadow root's
own `getSelection()` where Chrome and Electron give one, and its
`activeElement`. Where a tree has no selection of its own, the document's
serves. `selectionchange` stays on the document, where Chrome fires it.

Refused: `getComposedRanges`. It reads a selection, but the view also
places one, and a shadow root's `getSelection()` does both. Refused too:
a jsdom scenario. jsdom holds no selection inside a shadow root, so it
could never pass. Chrome proves it instead: every line example runs again
inside a shadow root, and the Enter example starts with a click, since a
person's click is what the view must read.

Costs Safari, which gives a shadow root no selection of its own; an
editor inside one there is untested.

## 2026-11-07 — A line draws its block in a span of its own, and ignores a stale selection

Two bugs showed in maia's plan, which draws each text as a line inside a
shadow root.

Backspace over the last letter of a mark crashed React in every line. The
browser removes the emptied element itself, and a line drew its block's
children straight under its root, so the rebuild removed that element a
second time. A line now draws its block as a bare `<span>` inside its
root, as a section draws a `<p>`, and the rebuild replaces that span
whole. Refused: keeping the root as the block and stopping the browser's
own delete. Every delete would then go through the model, which is a
larger change than the bug.

Inside a shadow root, the caret landed past a shortcut by the length of
its markup. Chrome fires `selectionchange` there after the input is read
back and before React redraws, so the view read the caret from the old
text. The view now ignores a selection read from a block whose DOM text
the model no longer holds. The redraw places the caret.

Costs one more element in a line's markup, which a host's styles may
need to know.

## 2026-11-07 — The pen joins the editor as @epure/pen

lea's pencil surface moves here, so lea's learning pad and maia's drawing
tools link one package, as they link `@epure/editor`. The namespace `Pen`
keeps `Ink`, `Pad`, `Case`, `Browser` and `Icon` from colliding in a
host.

The library is the domain and `ScribbleView`. The pad page, the recorder,
the event log and the lab are a playground, in a dev source that is not
published. `ScribbleView` called the log and the recorder, and the
recorder posts to the dev server, so they leave the view: it takes
`onEvent`, `onPoint`, `tools` and `rows`, and the playground passes them
in. The library's sheet holds every rule inside `.scribble` and imports
no tokens: the host gives them, as maia's themes do.

The cases stay in git, 2.5 MB, since they are the ink's test data. The lab
builds into this site's `dist/lab` before the docs.

Costs one more set of versions in the workspace: the pen keeps
`@epure/vitest` 2.1.0 and Vite 7.3.7, as lea had them.

## 2026-11-07 — The line becomes a block editor, with the tag of its root

minidoc's docs will draw each paragraph, item and title as an editor of
its own, so the host names the element the root draws as: `span`, `p`,
`li` or `h3`. A tag that is a `p` or an `h3` is not a line any more, so
`TiliaEditor.Line` becomes `TiliaEditor.Block`, with `~tag`, and the
core's line mode becomes the block mode: `block: true` in the fixtures,
`Doc.isBlock`, `Storage.readBlock` and `writeBlock`, `Shortcut.block`, and
the view's `~block`. The tag changes the root alone: the text is still one
paragraph of inline markdown, with no form, and Enter and Backspace at the
start still go to the host.

The document's field is `block`, beside the point's field of the same
name. Fixture titles say "a block editor", since "a block" is every
paragraph of a section.

## 2026-11-07 — A code span is fenced as CommonMark fences it

A code span that held a backtick was written with one backtick on each
side, so it read back broken. The writer now fences a code span with one
backtick more than its longest run inside, and puts a space inside each
fence when the text starts or ends with a backtick, or starts and ends
with a space. The reader drops one space inside each fence when both are
there and the span is not all spaces, as CommonMark does. Refused:
escaping the backtick inside the span. CommonMark reads no escape inside
code.

## 2026-11-07 — A callout is a start block and the blocks marked in it

minidoc's pages hold callouts, and a person selects across a callout's
edge on the first day: "it's not a tree. It will never be a tree." So the
section stays one flat list. A callout is a start block, of form
`Callout({kind, rest})`, and the blocks after it marked `inCallout`.
Membership is positional, as on the port and in the notation: a marked
block sits in the nearest start above it. `Edit.settle` drops a mark with
no start above it, so a deleted start leaves paragraphs with no rule of
its own.

A start's text is its author, a newline, and its date, so a caret in a
field is an ordinary offset, and the view draws the newline as a dot that
counts as one character, as an atom counts as its reference. Refused: a
point with a field of its own, which every edit and every comparison of
points would have had to learn.

The port writes a block in a callout behind `> `, with no closing row: on
the port a row is a block with an id, and a closing `:::` would have been
a row with no block. The notation writes the closing `:::`, as minidoc
does, since there a line need not be a block.

Costs a callout inside a callout, which minidoc allows and the editor
never makes, and undo across a callout, which waits for undo.

## 2026-11-07 — A code block is one block with its language as a field

minidoc's pages hold many fenced code blocks, and a fence read as an atom
kept the caret out of the code. A code block is now one block, of form
`Code({fence})`. Its text is the language, a newline, and the code, as a
callout's start is its author and its date, so the language is a field
the caret enters and the code's newlines are characters of the text. The
fence keeps its character and its length on the port, and grows only when
a line of the code would close it. Refused: an atom with an editor in
place, which a caret and a selection cannot cross. Refused: one block for
each line, which would have grouped rows into one fence on the port and
minted an id for every new line.

Enter reaches the shortcuts as a typed newline, so the fence shortcut is
one of the host's ordered list. Its `typed` is the document before the
Enter, so a backspace gives back the paragraph.

A delete from a paragraph into a code block keeps the code block and what
follows the range, and nothing joins. Refused: the code's other lines as
paragraphs, which needed ids that a delete has no way to mint.

Costs highlighting, which minidoc draws on its static page, and undo
inside the code, which waits for undo.

## 2026-11-09 — A table is a header and rows, each one block

A course compares things in tables, and a person needs a caret and a formula
in a cell. So a table is flat, as a callout is: a header block of form
`Table({aligns})` and blocks of form `Row`. The text of a row is its cells
joined by a newline, so a caret in a cell is an ordinary offset and the
arrows need no rule. On the port it is a GitHub table: the header is one row
of two lines, so no port row lacks a block.

Refused: one block for the whole table, where one changed cell conflicts with
any other change and a row has no id. One block for each cell, where two rows
added at one gap interleave their cells and break the grid. An atom with a
block editor in each cell, as maia's plan is, where a cell holds no formula
and a selection stops at each cell. A point with a cell of its own, which
every edit and every comparison of points would have to learn.

A table belongs to the editor, and not to minidoc's blocks: the editor exposes
the mechanics, minidoc's blocks a specific use of them, and a GitHub table is
plain markdown.

Tab reads an unfinished line that starts with a bar, and Enter reads the same
line, so the two keys agree on what a table is. Enter therefore makes a table
of a paragraph such as `|X| = 3`, and Backspace gives it back.

Costs: a new column rewrites every row, so it can conflict with an edit of a
row on the other side, and two columns added on two sides leave rows of other
lengths, which a read pads or cuts. Undo across a table waits for undo.

## 2026-11-09 — The core reads a file with a small reader

`Editor.Page` turns a markdown file into one section and back. Its reader gives
each line a shape and knows a short list of shapes: a paragraph, a title of
level 1 to 3, a `- ` item, a fence, a callout and a table. Other lines stay
opaque, as an atom of format `markdown` that holds their exact source. A host
names its own blocks through `~opaque`, which receives a block's opening line.

Refused: the full CommonMark block rules, which cost several hundred lines for
cases the editor does not hold. markdown-it passed in by the host, because the
core depends on nothing and could not test the cut alone. A list of words for
`~opaque`, because `note` is a language after a fence and a kind after three
colons.

An edited paragraph keeps its line breaks after the same words, in place of the
wrap at 76 columns that the Markdown page first proposed, so a diff shows only
the words that changed. The rule "a source that minidoc refuses is not written"
stays in minidoc: the core stores what the host gives.

Costs: the site renders with markdown-it, so the editor can cut a rare block in
another place than the site does. A paragraph with a line of an unknown shape
directly under it is opaque as a whole. A file with Windows line ends keeps them
in unedited blocks only.

## 2026-11-07 — The pen's colors open on a held finger, and the host keeps the settings

The six dots stayed bottom left all the time, and they were in the way.
They are hidden now. One finger held still for half a second opens them in
a circle around it; a tap on a dot chooses the slot and closes it, and a
tap away, a drag or the pen closes it too. The view's timer sends the
gestures a `Held` event, so the gestures stay free of time and the
scenarios need no clock. Refused: a timestamp on every pointer event.
Refused: Apple Pencil's squeeze, which Safari does not give a web page.

The pad kept its settings in a storage of its own, and lea gave it one
that wrote nothing, so a picked color was lost. Now the host gives the
pad the settings it saved, as JSON, and `onSettings` hands it each change
as JSON; `Pad.read` checks it, so a wrong field reads as its default.
Refused: typed settings across the API, which would leave the host to
check the colors.

Costs every host a change of `Pad.make`: lea saves the JSON beside its
theme and voice, and the playground in `localStorage`.

## 2026-11-09 — Every stroke keeps its color and its width

The global mode goes, with its switch. One width for every stroke made no
sense, and a new color in a lane no longer recolors that lane's strokes. All
six lanes are free. The Teacher palette holds the theme's text and accent,
and an orange, a magenta and a purple that have the same contrast on white
and on black. Refused: a switch kept for color only.

Costs the way back to a theme color in lanes 0 and 1, which is now Teacher. A
stroke in a theme lane takes its stored color, and no longer reads `--white`
or `--cyan` from the page.

## 2026-11-09 — The pen reads two tokens of its own, and theme tokens name a role

Teacher's text and contrast colors were fixed in the pen, so a theme whose
accent is not cyan could not change them. The pen now reads `--pen-primary` and
`--pen-secondary`, and an app maps them to its own tokens. A stroke still
stores its light and dark colors, so a file reads the same on a page with no
token. The theme tokens are renamed by role in maia, lea and this repository.
Refused: storing the page's color in the stroke, which stops it following the
reader's theme.

Costs an app one line of CSS for each token. A token must be `#rrggbb` or
`#rrggbbaa`, and any other form counts as none.

## 2026-11-10 — Teacher holds a red for teachers, and five tokens

Teachers expect a reddish color and a green. The orange, the magenta and the
purple were too close to tell apart. Teacher now holds, counter-clockwise from
12 o'clock: the text color, the contrast color, an orange `#ff7438`, a purple
`#9078e8` and a green `#009e77`. The contrast color sits at 10 o'clock, next
to the text color. The three colors stay apart for protanopia, deuteranopia and
tritanopia: the closest pair, the orange and the green under protanopia, is
0.074 apart in OKLab. The pen reads one token for each color,
`--pen-teach-main`, `--pen-teach-contrast`, `--pen-teach-orange`,
`--pen-teach-purple` and `--pen-teach-green`, in place of `--pen-primary` and
`--pen-secondary`. Refused: the same brightness for the three colors, with
4.5:1 on white and on black. At one brightness, a red and a green look alike
to a reader with deuteranopia.

Costs 4.5:1 on a light page: the three colors have 2.7:1 to 3.5:1 on white. A
stroke drawn at Teacher place 1 before this change keeps its stored color and
no longer follows the contrast token. lea and maia rename their two tokens.

## 2026-11-10 — The width steps through four steps in each octave

The width cell rounded a smooth curve, to 0.5 under 10 and to whole pixels
above, so the thin widths jumped and the wide ones crept. It now steps through
a table: four equal steps in each octave from 0.0625, up to 192. The step is
0.125 from 0.5, 0.25 from 1, and doubles with each octave. One step takes 9 px,
so 36 px still doubles the width. Refused: one fixed step for every width,
which is too coarse for thin lines and too slow for wide ones.

Costs the widest line, now 192 and not 200. A width outside the table, such as
3.2 from a host, moves from the nearest step.

## 2026-11-10 — Each lane and each Teacher place keeps its width and its opacity

One width and one opacity served every color, so a teacher who wanted a thin
orange and a wide, faint green set the width again at each change. Now a lane
keeps the width and the opacity chosen in it, as it keeps its color, and so does
each Teacher place. The settings hold them in `tips`, keyed `lane:2` or
`Teacher:3`, by name because the order of the palettes can change. The first
choice of a lane or a place gives it the current width and opacity, so a lane
never takes the width another lane left. The eraser keeps its own width,
`eraser`, 12 at first, and the width cell sets it while the eraser is chosen.
The width icon keeps one fixed size. While the pen is in the width cell, its path
shows as a line in the current color, at the width and the opacity it gives,
and the lift erases it. Refused: a width on each Compass color of a palette that
forks, which changes on every path and has no key. Refused: a lane with no tip
that follows the current width, because its width then drifts with the other
lanes.

Costs a write of the settings the first time a lane or a place is chosen. A
stroke's file does not change: it already stores its width and its opacity.

## 2026-11-10 — The finished canvas keeps half of the view on each side

A quarter of the view on each side left a blank edge after a fast pan, and
after a pinch that zoomed out past 1.5 times. The margin is now half of the
view, so the canvas is twice the view on each axis. The iOS guard still lowers
it: on an iPad Pro 13" the margin is about 36% of the view.

Costs memory: the finished canvas and its scratch canvas each hold up to 16.7
million pixels, about 67 MB each, where a quarter needed about 2.25 times the
view.

## 2026-11-11 — One finger scrolls when it starts mostly up or down

One finger chooses when it leaves the tap zone, and keeps that choice until it
lifts. From empty paper, a move whose vertical part is more than twice its
horizontal part scrolls the view up and down. Any other move circles. A finger
on a stroke or inside the selection's box moves it. A quick lift glides on,
and the speed falls by e every 325 ms. `Gesture` gives the direction with
`Grabs` and the lift speed with `Drops`; `Pad` decides what they mean, because
only the pad knows the strokes. Refused: the browser's own scroll with
`touch-action: pan-y`, which takes the pointer before the tap zone, so the
pad could no longer circle.

Costs a loop that starts downward: it scrolls and selects nothing. A drag from
empty paper outside the selection's box no longer moves the selection.

## 2026-11-11 — A command click opens a link in a section the person may edit

A click places the caret in a section the person may edit, so a plain click
cannot follow a link. A command click opens the link's address in a new tab,
and the caret stays where it was. The command key is ⌘ on macOS, where a
Ctrl-click opens the context menu, and Ctrl on other systems. The editor
opens the tab on the mouse down, which gives the page the right to open it.
A link the person may edit holds the hint "⌘-click to open" or "Ctrl-click
to open" as its title. A section the person may only read leaves the click to
the browser, and its links hold no hint. Refused: a popover at the caret with
the address and an "Open" button, which needs a pane, a place and a way to
dismiss it, for a gesture that people already know from other editors.

Costs a link's title, which the hint takes while the person may edit. A
command click always opens a new tab, even for a page of the same site.

## 2026-11-11 — Enter makes a callout, and an added atom opens its pane

`::: note` and Enter, at the end of a paragraph, makes the callout, as
`::: note ` and a space does. People end a line with Enter. A kind the host
does not know still splits the paragraph.

An atom the person adds, by a shortcut or from the host's menu, shows its
pane when its rule has one, so the source the person must now write is in
front of them. A selected atom that an act removes closes its pane.
Refused: a flag on the shortcut that opens the pane, which a menu's embed
would need again.

Costs: a formula from `$$ ` has no pane and still opens nothing.

## 2026-11-11 — A host declares its `:::` keys, and a fence is always code

`Page.read(text, ~kinds, ~blocks)` replaces `~opaque`. A host declares its
callout kinds and its own `:::` blocks, each key with its format. `::: key`
of a declared key is one block of the host's format, and Shortcut.colon makes
one from `::: key` and a space, or `::: key rest` and Enter. A fence is
always code, whatever its language. A person starts every special block the
same way, with three colons, and keeps fences for code, as they type them
everywhere else. This replaces `Shortcut.fenced` and `~opaque`, which let a
host own a fence.

Refused: a host's fence, `` ```states ``. A reader takes it for code, and a
person had two ways to start a block. Refused: a `:::` key that the core
guesses, any word that is not a callout. A host then could not tell a typo
from its block.

Costs: a page that drew a fence must be rewritten to `:::`. A `:::` block of
a key the host does not declare stays whole as markdown, and opens nothing.

## 2026-11-11 — Undo keeps documents, and goes back through the port's merge

A step of the history is the document before an act and after it, and
undo merges "after to before" into the document as it is now, with the
merge the port supplies. So an edit that landed from another client after
the step stays.

Refused: the browser's undo, which breaks across re-renders and rows, and
a stack of inverse edits, which would need an inverse for every edit and
would undo a landed edit with them.

Costs two documents of the section for each step, 200 steps at most, for
the session.

## 2026-11-11 — The clipboard holds markdown, written and read by the port

Copy writes the selection with `Page.write`, and paste reads with
`Page.read`, where each line of prose is a paragraph. A copy between two
editors and a copy into another app are the same markdown.

Refused for now: a private clipboard type with the exact blocks and atoms.
It was proposed and not chosen.

Costs what markdown cannot say: an inline reference pastes as its text,
and a host's block outside its `:::` keys pastes as markdown kept whole.

## 2026-11-11 — Undo calls the merge only when a row landed

When the section still shows the document after the step, undo gives back
the document before it, and calls no merge. A host with no row to land,
such as minidoc's pages, keeps the local in its merge, and undo did nothing
there but move the caret.

Refused: asking each host for a merge that undo can use. A host's merge is
for rows from other clients, and a host may have none.

## 2026-11-11 — A task is a form of its own

A task is the form `Task(done)`, beside `Item`, and not an item whose text
starts with `[x] `. The box is not text, as a heading's hashes are not, so
offsets count from the first letter and a tick changes no text. On the port
a task is a GitHub task, `- [ ] text` or `- [x] text`, and `- [ ]` alone is
an empty task. An item whose text starts with a box writes `- \[ ] text`, so
it reads back as an item. A split always opens the new task, because a done
task is done for its own text only. `::: plan` stays in minidoc's blocks:
its stages and `[/]` are its own use, and its todos can read through the
core later.

## 2026-11-11 — While something is selected, any drag moves the selection

One finger that drags while something is selected moves the selection,
wherever it starts: on empty paper, on another stroke, or far from the
selection's box. It never scrolls and never circles then. This replaces the
rule that only a drag inside the selection's box moves it. The owner asked
for it: with a selection, a finger moves it, with no scroll logic.

Costs: a loop no longer selects again while something is selected, and a
drag no longer moves another stroke's group. A tap clears the selection
first.

A finger on a stroke never selects. A drag from a stroke still moves its
ink group, but the lift leaves nothing selected, and no box shows while it
moves. Only a loop selects. The owner asked that a click on a curve never
select.

## 2026-11-12 — A display is a whole block, selected whole

A display holds one reference alone, so a selection holds it whole or not
at all. `Behavior.whole` says which forms are whole, and only `Display` is
today. A selected display is the atom selection the notation already has,
from the start of the reference to its end, so `Doc.selection` stays two
points. `Edit.select` moves an end that lands in a whole block to its far
edge, and `Edit.held` names the whole blocks a selection holds. The view
draws them with `data-selected`, and a host such as minidoc styles it.

In a section the person may edit, a first click on a display selects it, a
second click or a double click opens its pane, and a third click
closes it. Escape in the pane closes it and keeps the display selected. A
click in a sentence and a click by a reader still open the pane at once.
The owner asked for this because a click that opened the pane made a
display hard to select.

A drag that starts on a display runs the selection from it, as a drag from
text does. The browser starts no selection from an atom, so the view
follows the pointer and asks the browser where a caret would land. A second
click shows the pane when the button comes up, so that a drag shows none.
The owner asked for this: a drag from a display left the selection on it.

Rejected: a selection of blocks as a new kind in `Doc.selection`, since
every edit reads offsets; the rule in the view alone, since copy and delete
would disagree with the screen; and a grip in the margin, one more control
on every block and a small target on the iPad.

Costs: a person who edits needs two clicks to reach a display's pane.

## 2026-11-12 — A comment is a removable callout

A comment is a callout of the kind `comment`, with its author and its date
on the start, as any callout's. A host names the kinds that are removable,
and the view draws a × on each: a click removes the start and every block
in it as one edit. The core knows no kind by name, so the edit is
`Edit.removeCallout`, and the kind and its look are the host's. The owner
asked for it: an agent that proposes a change needs a note in the text
that goes away once it is handled.

Rejected: a `fixme` kind, too narrow for a remark or a proposal; and a
separate layer of comments beside the text, saved for later.

Costs: a comment is in the file, and in every copy of it, until someone
resolves it.

## 2026-11-12 — Selected cells are the selection's two points, marked as cells

A drag with Alt over a table selects a rectangle of cells, so a person can
clear, copy or fill a column of the course's tables. The selection stays
two points, with an optional `cells` on `Doc.selection`: the anchor's cell
and the focus's cell are opposite corners. `Edit.cellsOf` names the rows
and the columns once, and clear, copy, paste, the notation, the view and
the cards read it. A selection of cells is never a caret, so every edit
over a range goes through `deleteRange`, which clears the cells and keeps
the grid. The notation writes `«` after the bar of the first cell and `»`
before the bar of the last. The owner asked for it.

A table pasted in a cell fills the cells to the right and down, with its
header as a plain row. It adds rows past the last row and columns past the
last column, so nothing pasted is lost. A paste over selected cells clears
them first, as a paste over any selection does. Copy writes the cells alone
as a GitHub table whose header is their first row.

Rejected: reading cells from two points in different cells of one table,
since that is already a selection of text across cells, which bold and
delete use; a selection of cells as a new variant beside the two points,
which every edit that reads offsets would have to learn; and a list of the
selected cells, which can hold a shape that is not a rectangle.

Costs: two markers in the notation. A pasted table wider than the table
rewrites every row, as a new column does. A mark toggled over selected
cells still covers the text between the two points. A copy of cells writes
no `text/html`, since the page draws the text between the two points.

## 2026-11-12 — Enter under a selected display, and a paste opens no pane

Enter on a selected display opens no pane. The display stays, and an empty
paragraph under it takes the caret, as Enter at the end of a paragraph
does. `Edit.split` does it for a whole block held alone. Before, Enter
opened the pane, and in the core it replaced the display. The owner asked
for a new line.

An atom the person pastes shows no pane, for markdown and for a file. The
pane stays for an atom added by a shortcut or from the host's menu, whose
source the person must still write. A pasted atom already has its source.
`View.act` takes `~shows=false` for a paste.

Costs: no key opens the pane of a display. A second click or a double
click does.

## 2026-11-13 — The pen paints with WebGL2

The pen's ink is drawn by the GPU. Each finished stroke becomes a ribbon of
triangles once, in one buffer, and each frame draws all the ink again into
one canvas the size of the view. A pan or a zoom changes one matrix, and a
resize changes one canvas. A probe in the lab, `lab/gpu.html`, compared it
with the canvas painter on the iPad over 2,000 strokes: the owner found it
far better in speed and in look. The edges are multisampled, so the depth
test keeps a translucent stroke even where it crosses itself. The ink no
longer blends with the page: its layer takes `isolation: isolate`, so a
PDF's colors stay its own. Watercolor is laid at its opacity with normal
blending, which the owner found the best. This replaces the finished canvas
and its margin of 2026-11-10.

Rejected: tiles of 512 px for the canvas painter, which follow the ink and
fix lea's freeze on a resize, but keep a repaint at each zoom; the canvas
painter's large canvases, about 196 MB made again at each resize of lea's
pane; a smooth edge in the shader, which leaves a light line where a
translucent stroke crosses itself; watercolor with multiply, which needs
two passes for each stroke on a transparent canvas; and a grain brush,
which the owner keeps for a painting app.

Costs: a renderer of our own, with its geometry, its edges and its blends.
The multisampled canvas holds about 4 times the pixels of the view. A test
of the pixels needs a browser.

## 2026-11-14 — An image alone on its line is an atom

A paragraph of one line that holds only an image, `![alt](src "title")`,
reads as `Opaque("image")`. Its value is its line, and the writer gives back
the same bytes. The host draws it: minidoc's croquis and `@minidoc/live/edit`
each have a rule for it. An image inside a sentence, or with a line of text
under it, stays text.

Refused: an image in any place as an inline atom. The page writer cannot yet
write an inline atom back with its bytes, so a round trip would change the
file.

Costs an image inside a sentence, which shows as its source text. The editor
also refuses a drop (`insertFromDrop`), so minidoc takes an image by a paste
only.

## 2026-11-14 — The ink's mode is cover or glaze, for the whole layer

`ScribbleView` takes `mode`: `cover`, the default, or `glaze`. With `glaze`,
the ink layer multiplies a light page and screens a dark one, so a
highlight over a PDF keeps the black print. The host chooses the mode, and
the pen keeps its class names to itself.

Refused: a blend for each stroke, drawn by the GPU. The layer is isolated,
so a stroke can blend only with older ink, never with the PDF. Refused: a
rule in lea's CSS on the pen's class names, which a rename would break
without an error. Refused: the name `blend`, since the person chooses how
the ink looks over the page, not a blend function.

Costs: every stroke takes the mode, not only a highlight. A light stroke
does not show over black print, and a color over a colored figure changes.

## 2026-11-14 — A drag from empty paper waits 20 px, then scrolls or loops for good

A drag from empty paper records its path and moves nothing until it is 20 px
from where it touched. There it chooses once: a move mostly up or down
scrolls from that point, and any other move circles with the whole recorded
path. This supersedes the scroll that could turn into a loop within 100 px of
its start. That rule moved the view, then took it back, and stayed buggy.
Refused: a scroll that starts at 6 px and catches up the first pixels. The
cost: a scroll loses its first 20 px, and a loop that starts straight down
scrolls.

## 2026-11-14 — A touch never selects a stroke

A drag from a stroke goes through the same choice as a drag from empty
paper: it scrolls or loops at 20 px. Only a loop selects, and only a
selection moves. Refused: a drag from a stroke that moves its ink group. It
selected the group out of sight, with no box, and a finger meant to scroll
moved ink. The cost: to move one line, circle it first.

## 2026-11-14 — Shader effects are passes of host GLSL, and nothing runs on the CPU

The pen takes an effect as a list of passes: its own ink, ribbons of the
lines with a vertex and a fragment hook, instanced particles, and screen
passes that read what is drawn. The host writes the hooks in GLSL. A
particle is a function of its number and the time, so its physics lives in
the shader. Refused: a closed set of effects in the pen, and an aura on the
ribbon alone. The user asked for the most power: any stage, any scope. The
costs: each vertex grows from 32 to 52 bytes, and an effect redraws on each
frame.

## 2026-11-14 — The current choice is a setting

The lane, the Compass color and the tool live in the pen's settings, so the
host saves them with the rest and a reload gives them back. The user had to
choose the lane again on each reload. A saved eraser reads as the ink: a
student who reloads expects to write. Refused: fields of the pad beside the
settings, which the host never heard.

## 2026-11-14 — The host lays a backdrop under the ink, on the pen's canvas

lea drew its PDF as DOM canvases under the pen's canvas, moved by a CSS
transform. At a large zoom the print was blurred, and it lagged behind the
finger while the ink did not. Now the host gives tiles, images placed in pad
units, and the pen draws them first in its own frame. The glaze blends in
the canvas then, so the CSS blend is off. Refused: a backdrop as an effect
pass. A pass is GLSL, and tiles are images the host owns. The cost: the pen
holds the host's images on the GPU, and the host says which ones it keeps.

## 2026-11-15 — An atom has a form in the file, and a notation is the host's data

A file keeps its atoms. An atom in a line is `{{format value}}`, for a format
the host names, and an atom that is a block is `::: format` as before. A
host adds shorter spellings as data: a format, a start, an end, and whether
it is a block. `$\pi$` is then the atom `{{latex \pi}}`. The core knows no
format and no math. The rules are the same for every notation: the longest
start wins, an inline notation is tight and on one line, a backslash makes a
delimiter text, code keeps its text, and a start with no end is text. The
form in braces runs to its close across the ends of lines and across empty
lines. With no close in the rest of the file, its start is text. The section
holds only the reference, so a notation lives in the file alone.

One walk over lines, `firstFrom`, finds the line that closes a fence, a
`:::` block, a block notation and an open form in braces. It jumps a code
fence whole, so a `}}` in code closes nothing. Refused: a second walk for the
braces, and a stop at an empty line, which cut a muse score with empty lines
between its staves.

`Page.read` takes `~mint` and `~base`. With the base, a block that stays
keeps its id through `Identity.read`, and an atom whose format and value
stay keeps its id and its placement. A value that is not a string has no
form in a file: its reference stays, and the base gives the atom back.

Refused: a `$` rule in the core, which would put math in a package that
knows no format. Refused: the value of an inline atom written beside the
file, which a person or an agent who edits the file would not see. Refused:
a close at the first `}}`, since a LaTeX value often ends with a brace; the
close is the end of the first run of closing braces.

Costs: a value that holds `}}` before its end has no form in braces, and
only a notation can write it. An atom that changed in the
file takes a new id, so its placement is lost. The reader marks the lines
before it cuts blocks, so an open `{{format` takes every line down to the
next `}}`, whatever their shape, and a forgotten close takes the text
between. A callout that holds a block
atom is still one opaque block. The clipboard still writes a reference.

## 2026-11-17 — The pen answers only the start and the end of a touch

In Safari on the iPad, the pencil and the fingers stopped after a rest of
about a second, while the page was free: Safari sent the hover and no touch,
until no touch came for a moment. It came about once in ten rests, in fast
taps and in normal writing. The cause was a listener, not passive, for the
move of a touch or for a gesture: Safari waits for the page at each of these
events.

`blocksGestures` now answers `touchstart`, `touchend` and `dblclick` only.
Safari decides its scroll, its loupe and its double tap at the start of a
touch, and the surface keeps `touch-action: none`.

The pen alone was not enough. proc had a listener of its own, not passive,
for `touchmove` on its board, and the freeze stayed until it was passive
too. The board is not around the pen's page in the document, but the page
lies over it on the screen. So a host must set no listener, not passive, for
`touchmove`, `gesturestart` or `gesturechange` under the pen's surface.

Measured in proc, with rests between strokes: 7 freezes in 73 rests with
every listener, 2 in 34 with the pen fixed and proc's listener left, none in
87 with both fixed.

No scenario proves it: the fault needs Safari on the iPad and a real pencil.
Refused: no touch listener at all, which gave no freeze but let Safari make
clicks and double clicks, and the ink then waited for the lift of the pencil.

Costs: the reason why the probe page, with listeners for the same events,
never froze is not known. `packages/pen/probe/proc-watch.js` is the journal
that found it: a host loads it before its own code.

## 2026-11-17 — The pen says when Safari froze the touches

A host can set the listener that freezes the touches again, and nothing told
it. The pen cannot see a host's listeners. It sees the freeze itself: the
pencil's hover goes on, and each lost touch is a stop of the hover, a pause
of 90 to 600 ms that ends 2 to 100 px away. Five stops in a row, with no
contact of the pen between them, set `pad.touchesFrozen`, and the view
writes one warning to the console with the rule for a host.

The numbers come from the journal of proc on the iPad. Replayed through the
rule, the 33 journals of that day give the 12 freezes that the journal
counted and no other: the longest run in a journal with no freeze is 4,
and each journal with a freeze has a run of 8 or more.

Refused: a test event sent through the page to find a listener that cancels
it. proc's listener cancelled a move only during a pinch, its board was not
around the surface, and a false touch runs the host's own listeners.

Costs: the warning comes after the first freeze, not before. The surface
hears the hover only over itself. A contact of the pen on a host's button
does not start the count again.

## 2026-11-17 — The pen file keeps the flag of a width that follows the pressure

A stroke holds the pressure of each point and a flag that its width follows
it. The file kept the pressures and not the flag, so a stroke lost its
changing width at a reload. The flag is now bit 3 of the stroke's flags,
written only with the pressure channel.

Refused: to read the flag from the presence of pressures in an old file.
Anna chose that only strokes saved after the fix follow their pressure.

## 2026-11-18 — No character ends a bold or an italic run

A period typed at the end of a bold run landed outside it. That broke
`18.5`, `e.g.` and a bold `Proof.` at the start of a paragraph. Now a
period, a comma and a space extend the run as a letter does. Cmd+B or
Cmd+I on the caret ends the run, and so do the closing markers. A code span
keeps its rule: punctuation or a space typed at its end lands outside.

Refused: to put the period outside when a space follows it. The cut helps a
bold term at the end of a sentence, and harms `Proof.`, `Theorem 3.` and a
bold text of two sentences. It also changes a character already on the page.

## 2026-11-18 — An extra blank line in a file is an empty paragraph

`Page.read` kept every blank line as the gap before the next block, so the
editor hid the space a writer left in a file. Now one blank line parts two
blocks and is no block, and each other blank line is an empty paragraph with
its own id. The frontmatter and a callout's start part the block under them
in the same way. At the top of a file with no frontmatter and at its end,
every blank line is an empty paragraph. An empty paragraph writes one blank
line and takes none before it, so an unedited file keeps its bytes, the
spaces of a blank line included. A paste does not change: its blank lines
make no block. Blank lines before a callout's closing `:::` stay hidden.

Refused: every blank line as an empty paragraph. Each two blocks of every
file would then show one. Refused also: to keep the blank lines hidden in
the gap, where no act can reach them.

Costs: a file with two blank lines before each heading now shows an empty
paragraph before each heading. A merge and a sync carry more blocks. Two
blank lines between two items part the list in two. An empty paragraph at
the end of a callout writes a blank line before `:::`, which reads back as
no block.

## 2026-11-18 — A host colours code through a `highlight` function

A host gives the view a `highlight` function. It receives the language and
the code of a code block, and the languages of the code blocks directly
before and after it. It answers HTML, attributes for the `<pre>`, or
nothing. A read-only view draws the HTML in place of the code. An editable
view keeps the code as plain text and draws the HTML in an inert layer over
it, which counts as nothing.

Refused: the spans in place in an editable view. Each key would redraw the
spans under the caret, and a host's HTML could break the caret. Refused
also: the layer in a read-only view. Copied HTML would hold the code two
times. Refused also: tokens as data in place of HTML.

Costs: the code draws two times, as text and as the layer. The layer needs
a CSS contract: the plain text transparent under `[data-highlighted]`, and
the layer in the same font, white space and tab size. A hydrated editable
page holds the code two times, and so does HTML copied from it. The view
trusts the host's HTML as it is.

## 2026-11-20 — A numbered item holds its number, and every edit renumbers

A numbered item is a block of form `Numbered({number, box})`, so it holds
the number it shows and, as a numbered task, its box. `Edit.settle` and
`Storage.read` renumber: the first item of a list keeps its number, and
each item under it takes the next. A list ends at any other block and at a
callout's edge. A moved item takes the number of the place it moves to, so
moving the first item down keeps the start of the list. On the port a
paragraph that starts with a number and a dot escapes its dot, `1\. `, as
CommonMark reads it; the notation writes `\1. `, as for its other prefixes.

Refused: a number computed from the position alone, with no number in the
form. A list could then not start at three, and a list that leaves a block
could not keep its numbers. Refused also: a moved item that keeps its own
number, which starts a list at two when its first item moves down.

Costs: an item written again takes the number the editor shows, so a file
that writes one before every item gets the real numbers on the items an
edit touches. A list of dashes and a numbered list in a row write a blank
line between them, so a number under a dash never reads as text of the item.

## 2026-11-20 — A host joins the blocks of its packages with one list

A package exports blocks: its `:::` blocks with the format of their atom,
its callout kinds with their labels and whether they are removable, the
formats and the notations of its atoms, and its shortcuts. In the view, its
blocks also hold the rules that draw its atoms. A host gives the editor a
list of blocks, and `Page.read`, the clipboard and `View.prepare` merge
them. A merge of blocks gives blocks. When two blocks name the same thing,
the later blocks win, and a kind keeps the place of the first blocks that
name it. The shortcuts are the blocks' own, the later blocks first, then
their `:::` blocks, the markdown shortcuts and their callouts.

Refused: two lists, blocks for the core and rules for the view. A host
would wire the two again, and a package would export two things. Refused
also: a separate type for the merged blocks. A merge gives blocks, so a
merged list can be merged again. Refused also: the word "sets".

Costs: every host breaks, minidoc included, and moves to the list. A host
can add shortcuts but can no longer remove the markdown ones. `open
Editor` hides the view's own `Blocks`, so a view module names it before
the open.

## 2026-11-20 — The glaze lays the whole ink once over a backdrop

On a backdrop with the glaze, the painter draws the ink alone over a clear
ground with the normal blend, copies it to a texture, draws the paper and
the backdrop, and lays that texture once with the glaze's blend. An opaque
stroke covers the strokes under it, and the whole ink multiplies a light
page or screens a dark one, as the CSS blend does with no backdrop. Each
stroke had blended with the page and with the ink under it, so a blue pen
at full opacity was darker where two strokes crossed. Without the glaze or
without a backdrop, the painter draws the ink straight on the canvas, as
before.

Refused: a multisampled framebuffer of our own for the ink, with its own
depth and stencil. It holds about 8 times the pixels of the view. The ink
is drawn on the canvas, which is multisampled already, and the copy reads
it down to one sample a pixel.

Costs: one texture the size of the canvas while a backdrop is glazed, one
more copy and one more clear each frame. Effect passes other than the
ink still blend one by one.

## 2026-11-22 — The pen draws only the points the pencil wrote

Measured on the iPad in Safari 26.5: from a pencil point to the frame
that draws it, about 15 ms. The pen's handler takes under 1 ms, and the
GPU takes 3 ms a frame. Safari draws the page at 60 Hz, so each point
waits up to 17 ms for its frame. The pen's own code is not the cause.

Refused: drawing the points that Safari predicts after the pencil (3 or 4
points, about 16 ms ahead), and drawing them on to 6 or 20 points. Anna
tried each one on the iPad. A stable, controlled line is better than a
line that reaches further and overshoots in small scribbles.

Kept: the surface's place is read once for each pointer event, not once
for each of its coalesced points.

## 2026-11-22 — The ring keeps the strength as a share of the strongest

The strength of a color is a share of the strongest strength that fits its
lightness and its hue in sRGB. The ring of hue and the ring of lightness
keep that share, and the ring of strength sets it from 0 to 1. A full blue
turned to cyan stays a full teal, and made lighter becomes a bright cyan.
The rings kept the strength itself. A cyan at the blue's lightness could
hold only a weak strength, and a lighter value then stayed pale: Anna
could not reach a bright cyan from the blue well.

The ring has a center of 36 px and a band of 56 px. With no buttons in the
center, a smaller center lets the pen go round it from one hue to the
opposite one. A well with no color of its own opens on a middle green, so
the band shows hues and not a grey. The hue changes from the first move,
and the well shows the color under the pen. A lift within 6 px of the
touch stays a tap, so a shake of the pencil keeps a theme color.

## 2026-11-23 — The normal pressure is the writing hand's, 0.08

A line drawn with pressure has the pen's width at the normal pressure. The
normal was 0.163, from the lines of the pressure trial of 2026-11-15. In
that trial Anna pressed on purpose to draw each width. When she writes, she
presses about half as hard: her lines with pressure came out at 0.3 times
the width of the lines without it. So the pressure only made a line thinner.
The normal is now 0.08, and the power stays 1.7.

Refused for now: to measure ten lines first, or to learn the normal from
the median pressure of the recent strokes. Anna chose the fixed value.

## 2026-11-23 — The normal pressure is a setting

The normal pressure moves from a constant of the ink to a setting of the
pad, `normal`. The trial page moves it with a slider while Anna draws, and
the lines drawn with the pressure are drawn again at once. A stroke keeps
its pressures, not its widths, so a new normal changes its width. The
default stays 0.08 until Anna picks her value on the trial page.

Refused: to keep the constant and reload the page for each value. Anna
needs to see the width change under the slider. Cost: a new normal draws
every line again, as any other setting does.

## 2026-11-23 — Anna's normal pressure is 0.1

On the trial page, Anna moved the slider until a line with the pressure
felt as wide as a line without it. That happened at 0.1. The default of the
normal is now 0.1. The normal of 0.08 drew her lines too wide.

## 2026-11-24 — No move on Alt or Cmd with an arrow

Alt and Cmd with an arrow belong to the caret. They go to the start of a
word, of a line or of the document, and Shift with them selects. The
editor took Alt-Up and Cmd-Shift-Up to move a block, so a person lost
those strokes. The keys are gone. `moveUp` and `moveDown` stay in the
model, and no key runs them until a new way to reorder rows and blocks
is chosen.

The table keys Ctrl-Alt with an arrow are gone too. They hold Alt, and on
Linux they switch the workspace. `rowBelow`, `rowAbove`, `columnRight` and
`columnLeft` stay in the model. Shift-Enter still adds a row under the
caret's row, and Tab in a row's last cell still adds a column.

## 2026-11-24 — A grip reorders blocks and table rows

A grip in the margin carries a block, a selection of blocks, a callout or
a table row, and a line shows where it lands. It shows beside the block
under the mouse, or else beside the block that holds the caret, since a
finger on the iPad has no hover. Typing hides it. The model's `Edit.drop`
holds every rule of a drop, and the view shows a line only where a drop
changes the document.

The drag uses pointer events and listens on the document, so a mouse, the
pen and a finger take one path. The block that a drag reaches is the one
level with the pointer. A person drags the grip up or down the margin,
where no block is under the pointer.

Refused: HTML drag and drop, which needs a long press on the iPad and
competes with the drag of text in a `contentEditable`. A grip inside each
block, which the read-back would have to skip. The element under the
pointer, which missed every drag along the margin. Cost: the view measures
every drawn block on each move of a drag.

## 2026-11-24 — A click on a grip opens a menu for rows and columns

A click on a row's grip opens "Add a row above", "Add a row below" and
"Remove the row". A grip above each column opens the same choices for
columns. A choice puts the caret in a cell and runs `rowAbove`, `rowBelow`,
`deleteRow`, `columnLeft`, `columnRight` or `deleteColumn` in one act, so
one undo takes it back. The model gains no edit. A row's grip, its menu
and its line sit at the table, which may stand away from the editor's left
edge.

Refused: Ctrl-Alt with an arrow, which holds Alt. A plus on the table's
edge, which a finger on the iPad never sees. Cost: a click on a row's grip
shows the row's ghost for the length of the press.

## 2026-11-24 — A closing marker ends its run

A `_` or a `*` typed at the end of an italic run ends the run, and the
marker is not inserted. Two `*` or two `_` at the end of a bold run end it.
Before, `_intention_,` could not be typed once the caret was at the end of
an italic run, after an arrow, a click or Cmd+I. The comma and the `_` both
extended the run. The shortcut `closing` comes before `bold` and `italic`.
The view redraws a block a shortcut answers, even when the answer is the
block as it was before the input.

Cost: a `_` or a `*` cannot be the last letter of an italic run by typing.
Cmd+I still allows it, and so does a backspace right after the marker.

## 2026-11-26 — A footnote's definition is a form, and its reference is text

`[^cover]: ` starts the definition of a footnote, as GitHub writes it. The
definition is a form of the core with its label, as a heading is, so the
writer writes its prefix and no backslash before it. Its text may go on in
lines indented under it. A blank line, then an indented line, keeps it
opaque. A definition directly under a line of a paragraph is not read.

A reference, `[^cover]`, stays characters of the text, under no mark. The
model, the merge and the writer do not change. The view finds the
references outside code spans and numbers each label that a definition
holds at its first reference, in the order of the blocks. A reference to a
label with no definition stays text. The first reference to a label takes
the id the definition links back to.

Refused: a reference as an atom, which has an id, hides its label from the
merge by words and draws as missing with no definition. A mark kind for a
reference, which the model, the writer and the merge would all carry for a
drawing alone. Cost: the view scans every text block for references after
each edit.

## 2026-11-26 — A veil draws a source folded while no caret touches it

A reference to a footnote and the prefix of a marked code span draw folded:
an element with `data-atom`, which counts as its characters, as an atom
does. A caret at the start, inside or at the end of the range shows the
source as text, in a `.veil` span. A range is no caret, so a drag leaves
a veil folded. A page the person may only read has no caret, and draws no
`data-atom` and no `contenteditable`. A definition's number and its link
back count as nothing.

Refused: CSS `display: none` on the source, since the browser moves the
caret over hidden text in its own way and the offsets drift. Cost: a line
changes its width when the caret comes to a veil.

## 2026-11-26 — The host marks a code span by its prefix

The view's blocks take `marks`, each a prefix and a name. The core knows
none. A code span whose text starts with a prefix draws `code--<name>`. A
word of letters, digits and dashes between the prefix and the first space
adds `code--<name>-<word>`. The prefix, the word and one space fold. With
no space after the prefix, the prefix alone folds. A span whose text up to
its first space is not a word draws as plain code, so `!= x` stays code.
A merge keeps one mark for each prefix, and the later blocks win. The
longest prefix that fits wins.

## 2026-11-26 — A code span ends as bold does

A period, a comma or a space typed at the end of a code span extends it,
as it extends a bold or an italic run. A space in code is content. A
backtick typed at the end of a code span ends it, and the backtick is not
inserted, as `_` ends an italic run. A dead backtick arrives with the key
that ended it, and that key stays after the span. The code span is no
longer the exception in the pending marks. A note in code, such as
`` `! proof to write` ``, then takes the words typed at its end.

Refused: the rule that a code span is one identifier, so punctuation or a
space typed at its end lands outside it. It cut every note and phrase in
code. A rule only for a span that holds a space, which a span of one word
would break at its first space. Cost: a comma typed right after `U` goes
into the span, and a backtick or the code key ends it.

## 2026-11-27 — A new line in a paragraph is a newline in its text

Shift-Enter in a paragraph, an item, a numbered item or a task puts a
newline in the block's text. The block stays one block. `Page` reads a
backslash or two spaces at the end of a line as a new line, and writes a
backslash. An item's next line takes the item's indent. The notation goes
on in the next line after a lone backslash, as markdown does.

Refused: two spaces at the end of a line on write. They are invisible, and
many editors strip them. Cost: a new line at the end of a block is lost on
reload, since markdown draws no break there.

## 2026-11-30 — A frontmatter text is a line, a list of texts is a list of lines

`FrontFields` draws a text as a `Block`, with the host's blocks, so a title
holds inline math. A list that holds at least one item, and only texts, is
a `<ul>` of `Block` lines keyed by index. Enter cuts an item in two.
Backspace at the start removes an empty item, or joins an item to the one
before. `Page.readLine` and `Page.writeLine` read and write one line with
the host's notations; a line is never a heading or an item. The YAML
writer puts a changed item in place of its scalar alone, and writes a list
between brackets again between brackets.

Refused: a `View` in a forced list mode, which needs a section and a
storage for each list. One `Block` for the whole list. `editable` on the
engine: one page holds many engines, so minidoc keeps one page signal.
Cost: a list with a number, a list of maps and a map stay YAML, read-only.

## 2026-11-30 — A change with a selection goes to the selected strokes only

While strokes are selected, the tray's colors and brushes go to the
selected strokes. The pen and the wells keep their own, so a tap that
clears the selection gives the tray back the pen as it was. The tray shows
the look the selected strokes share, and starts wider, thinner, more and
less from it, or from the pen when they differ. While the pen moves on the
tray, the selected strokes show what the lift would give: the pad keeps the
strokes from before the move and restyles them from there, and the lift
makes one step of the history. A double tap takes back what its tap gave
the selection. The line of a width shows at the zoom of the page, so what
shows is what the stroke draws; the width stays in pad units.

Refused: changing the pen with the selection, as before. A width chosen for
one line then became the width of the next line drawn. Refused: opening the
ring on the look of the selection. The text color has no strength, so the
band of hues would show only grey. Cost: each move that changes a step
restyles every selected stroke, and the painter sends them to the GPU
again. The wells still draw their width as a sign, on a scale of their own.
Pressure and drop still go to the pen, because a stroke does not hold
them. The ring's color shows on the strokes after a move of 6 px; a
shorter move is a tap. Anna kept these choices on 2026-11-30.

## 2026-11-30 — A link card replaces ⌘-click, and `onFollow` lets the host follow a link

This replaces the command click of 2026-11-11. A caret in a link shows the
link's card under it, or in the host's `paneAt`: the address, Open, Edit and
Remove. A click on a link puts the caret in it, so the click shows the card.
The browser may put that caret just outside the link at its edge, so a click
that leaves the caret outside the link puts it at the link's end. Edit turns
the address into a field: Enter writes it, Escape keeps the old one, and an
empty address removes the link. Remove keeps the words. Escape, or a caret
that leaves the link, closes the card. A person who may only read follows a
link with a click, and sees no card.

Open gives the address to the host's `onFollow`. A host that routes its own
pages, such as minidoc, follows a `#slug` or a page there. With no
`onFollow`, an address on the page's own site opens in the same tab, and
any other in a new tab, both through `window.open`.

Refused: ⌘-click, which opened a new tab the host never saw, so in minidoc a
⌘-click on `#compactness` opened the same page again. `location.assign` for
the same tab, which jsdom does not implement, so no scenario could see it. A
card held in the document: the card is the view's, and opening it should
not change the document. A card for a range: a selection over a link is for
marking text. Cost: a link's card takes the space under the line while the
caret is in the link, and Escape is one more key to learn.

## 2026-11-29 — The vertex shader cuts the curves, and a frame draws only the ink in view

A finished stroke goes to the GPU as its cubics, and the vertex shader cuts
each one into pieces by Wang's formula on the screen, with a quarter pixel
of tolerance and 16 pieces at most. A zoom never builds the buffer again.
An R-tree finds the ink that meets the view, and the file gives each band
the box of its ink. PEN.md holds the details.

Refused: instanced drawing, because WebGL2 on iPad Safari has no base
instance, so each range would bind its attributes again. A CPU cut done
again at each zoom step, because it builds the buffer again. A distance to
the cubic in the fragment shader, because it costs at each pixel and a
width that changes makes it hard. A packed R-tree with a loose list,
because the dynamic tree existed and was used. A buffer sorted by place,
because translucent ink would blend in the wrong order. Cost: the curves
and the strokes' colors live in two float textures, and the GLSL repeats
the math of `Curve.res`; a test checks that their constants agree.

## 2026-12-01 — Backspace over whole selected rows removes them

When selected cells fill every column of their rows, Backspace, Delete and
cut remove those rows. A part of the rows is cleared, as before, and so is
a selected column. The header stays: its cells are cleared. A row is a line
of the markdown, and a person who selects whole lines and presses Backspace
expects them to go.

Refused: removing whole columns too, because a selected column is the usual
way to empty its values, and a removed column loses its title. Keeping the
clear, because it left empty rows to remove one by one. Cost: the same
keys clear or remove, by the shape of the selection. Anna chose this on
2026-12-01.
