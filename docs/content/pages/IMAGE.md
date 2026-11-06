# Images

A reader pastes an image into a section: a figure of an open cover, or a
schema of a proof. This page says where the image lives, how an image that
is already stored loads, and how a pasted image is added. The second case
reuses the first. It is a proposal. The section "What `storage/binding`
offers" lists what the design needs from the code that connects the editor
to its storage.

## The image is a record

An image is not text, and it does not live in the section. The storage
keeps it as a record of its own. With radif, the record is a row of the
root class `Image`, with these fields:

| Field | From | What it holds |
| --- | --- | --- |
| bytes | `File` | the file, as the storage names it: the object's key, the key that opens it, a digest, a size and a media type |
| title | `Titled` | the file's name |
| description | `Described` | the text a reader who cannot see the image reads |
| width, height | `Sized` | the size in pixels |

`Image` descends from `File`, which holds the bytes and requires `Titled`.
`Image` declares no field of its own. It requires `Described` and `Sized`.
Every field is required. A decorative image says that it is decorative.

A viewer that knows only `Sized` can size the space before the bytes
arrive. An app's own class, such as a `Photo`, descends from `Image`, and
the editor draws it as an image. A `Video` is a sibling of `Image`: it also
requires `Timed`, which holds its duration in seconds.

The section holds an atom of type `image`, and its text is the record's id.
The atom says where and how the section shows the image. The record says
what the image is. So the section never holds bytes, and any viewer that
knows the image record can draw it.

A section names its document through `Attached`. A pasted image carries no
`Attached`: the atom names it, and no list shows it. A photo that a reader
uploads to a project carries `Attached`, so the project's list shows it.

The storage may name the bytes by a key that changes, for example when an
upload is refused and starts again under a new key. The record takes the
new key. The section does not change, because it names the record and not
the bytes.

## The atom holds a value and a placement

The section is a row of the root class `Section`. It stores its blocks,
its atoms and its uses as three lists of compounds. A block is its id and
its text. An atom is its id, its value and its placement. A use is a slot,
the atom's id and the rule's name for it, and the row it shows.

```
blocks: array<Block>   {id, text}                   text is Prose
atoms:  array<Atom>    {id, value, placement}       both are Custom
uses:   array<Use>     {slot, row}

["f1", ["latex", "\\bigcup_{i \\in I} U_i \\in \\tau"], ["placement", {}]]
["f2", ["image", ""], ["placement", {"width": "50%", "rotate": 90}]]
["f2.src", "r42"]
```

The value is a format's name and a JSON value: the LaTeX of a formula, a
score with its options, or the empty string of an image. An atom holds no
row id: the image's row is its use `src`. The placement is how the atom
sits in its block, in radif's own format `placement`, the same for every
format: a float, a width and a rotation. An atom with no particular
placement has `{}`. The editor owns both, and radif reads neither.

A block's text merges word by word. An atom is a compound, and it merges
whole: two readers who change a formula, or one who changes the image and
one who resizes it, conflict, and no merge makes an atom nobody chose.

A section requires `Attached`, since it always sits in a document.
`Attached` has one field, `parents`, a list of placements, each a parent
and a position. The sections of a document are one indexed seek back
along `parents`, in position order. A section needs no title: its
heading, when it has one, is a block. The document is the root class
`Document`, which requires `Titled` and takes `Attached` when it sits in
another document. Its `extension` says what it opens as, such as
`course`. The top document, the course, carries no `Attached`.

The radif croquis stores the root `Document` and `Section`, and defines no
class of its own. The founder's client makes one Document under their
Personal node, and one Section under it whose `parents` names it. The port
carries each atom's format, value and placement, and the section's uses,
and the binding writes them back.

Four parts share the work:

- **`@epure/editor`** knows no image. It holds the atom like any other.
- **`@tilia/editor`** knows no image either. It follows the rule each type
  declares, and it knows nothing of what that rule draws.
- **`storage/binding`** is the code that fills the editor's storage port.
  It gives the image of each row, and it turns a pasted file into an atom.
- **`app`** is the top layer: the demo, or a course over radif. It declares
  the `image` rule, keeps the loading states and draws them.

## The layers

An image is drawn from seven layers. Each layer lies over the one below
it. Two of them are typed: they hold what the device has and the storage
does not have yet.

| Layer | What it holds | Who writes it | Who reads it |
| --- | --- | --- | --- |
| view | the rule's drawing and pane, over the image of a row | `app` declares them | the reader |
| blob | the pasted file, typed over the bytes until they are stored | `storage/binding`, from `paste` | the renderer, before the bytes |
| bytes | the stored file, and how far its download is | the storage, after the upload | `storage/binding`, which fetches them for the renderer |
| image row | the record: title, description, size, and the name of the bytes | `storage/binding`; the rule's editor through it | the renderer, which draws a placeholder of that size |
| typed | the atom's value, placement and uses on screen, typed over the section row until it is saved | `@epure/editor` | `@tilia/editor`, which gives them to the rule |
| atom | `{format: image, value: "", placement}` and its use `src` in the section row | `@epure/editor`, from the atom that `paste` returns | `@tilia/editor` |
| block | the display block that places the atom | `@epure/editor`, by `embed` | `@tilia/editor` |

The drawing reads the three lower layers through the typed text: its
use `src` names the row. The binding gives the image of that row from the
three upper layers of data: the image row, the bytes and the blob. The
drawing never reads a row.

`@epure/editor` manages a new atom. A paste into an empty paragraph keeps
the block list, so the atom stays typed and is not saved at once. The
drawing reads the use on screen, and not the saved row, or that image
would not load until the save.

The blob lies over the bytes while the upload runs, like typed text over
the row. Unlike typed text, it stays once the storage holds the bytes: it
is the same image, and a new source would blink. `storage/binding`
releases it when no atom on screen holds the row.

## One rule per format

An image draws the way a formula draws. The host hands the view its rules
by format, and an atom names its rule by its format. A rule has two parts.
Its data parses and encodes the value. Its view draws the atom, and may
give an editor and a pane, each a React component:

```
rule<'v>:
  data.parse:   JSON.t => result<'v, string>    reads the value; an error draws the atom as invalid
  data.encode:  'v => JSON.t                    writes a value an editor or a pane changed
  view.render:  {atom, value, placement, display}                        draws the atom
  view.editor:  {atom, value, placement, display, onChange, onLeave}     draws in place of the drawing
  view.pane:    {atom, value, placement, onChange?, onLeave}             draws for the selected atom
```

The editor imposes no parser: an app that keeps Sury schemas parses with
them in one line. A value its rule refuses draws as invalid, opens
nothing, and is saved as it came. The placement is not the rule's: the
view reads it, as `Placement.t`, and hands it to the rule's components. A
key the view does not know is kept.

The view mounts the components with `React.createElement`, so they may use
hooks. In a section the person may edit, the editor draws where the atom
draws and stays drawn. What happens inside it is the rule's. A click on
an atom selects it, and the view shows its pane: in a slot the host gives
with `paneAt`, or under the atom. A rule with neither an editor nor a pane
enters the editor's box. In a section the person may only read, every
atom draws with `render`, and a pane gets no `onChange`.

The callbacks of an editor and a pane are:

```
onChange: {value?, placement?, uses?} => unit    typed; the view encodes the value and writes the placement
onLeave:  unit => unit                            gives the caret back to the text, after the atom
```

`onChange` goes through `@epure/editor`, like a typed letter. The change is
typed until the save, it can be undone, and it merges. A new file is not a
value: the pane hands it to `paste` first, and writes the row it returns
as the use `src`.

`latex` and `image` are two rules of the same shape:

| Rule | render | editor | pane |
| --- | --- | --- | --- |
| `latex` | KaTeX, inline or in display mode | none | none: it enters the box |
| `image` | a placeholder, then the image, placed by the placement | none | the float, the width, and a new file |

`Image.rule(~image, ~hold, ~replace?)` takes the image of a row from the
binding, read from tilia, so the drawing follows it. The drawing holds its
row while it is mounted and lets it go when it unmounts. While a new row
loads, it keeps the image it drew last on screen, so a replaced image does
not blink.

### The editor holds stable objects

The core is a value: every act returns a new document, and its atoms are
new records. `@tilia/editor` holds the section in `Live`: the core's row
and document, and one tilia object for each atom id.

After every act, save and landing, `Live.sync` writes the new document
into the same objects:

- An atom keeps its object while its id stays in the section. A new value
  is written into it. Its placement and its uses are merged key by key: a
  changed value is set, a missing key is deleted, and an equal value is
  not written.
- A new id gets an atom object.
- An id that leaves the section loses its atom.

So a change reaches only what reads the part that changed. A resize
writes a key of the placement, and the drawing draws again. The rule's
component stays mounted, so a landed row hands an editor its new value and
the editor keeps its focus.

### One image for each row

The binding keeps one tilia source for each row, made on its first read.
Its setup reads the record and its bytes from radif, so tilia runs it
again when they change, with the previous image. Two atoms that show one
row share its image. When no atom holds the row, the binding waits one
tick, then releases the file and drops the source. So a block that is
built again, and mounts its atom again, does not load the image again.

When the storage holds the record and the bytes on the device, the
source sets the image at once, in the same tick.

## Loading an image

A section arrives with an atom `{type: image, text: <record id>}`.

```flow An image already stored, drawn when its section opens
@tilia/editor | opens the section and draws the atom through its rule
app | the image drawing reads the image of the row its use names
storage/binding | builds the row's source, fetches the record and the bytes, and sets each state it reaches
app | draws each state
```

A draw reads the source, so it runs again each time the source sets. The
editor does not see the change. The image model is `Image.t` in
`@tilia/editor`:

```
image:
  Loading(record)                           the row is on its way
  Uploading({record, meta?, src, progress?})  this device holds the file and stores it
  Downloading({meta, progress?})            the bytes are on their way down
  Missing(record)                           no such row, or the reader cannot reach it
  Ready({meta, src})                        the bytes are stored and on the device
meta: {record, object, width, height, title, description}
progress: {done, total, state}
upload: Waiting | Offline | Sending | Saving | Retrying(reason) | Stopped(reason)
download: Offline | Receiving | Checking
```

- `Loading` draws a placeholder of one line.
- `Uploading` draws the file, with the upload over its bottom right
  corner: "Uploading 50%" with a bar while it sends, or what it waits
  for: "Waiting for the network", "Saving", "Trying again", or why it
  stopped.
- `Downloading` draws a placeholder of the image's width and height. While
  the bytes come down, a ring in its center shows how far they are.
- `Missing` says that the image is not available.
- `Ready` draws the image alone, with the description as its text for a
  reader who cannot see it.

An image that only came down shows no overlay once it is ready.

`@tilia/editor` ships no styles. A host draws an image's display atom as a
block, `.atom--display { display: block; }`. An atom otherwise shrinks to
its content, and a placeholder wider than the column would overflow it.

A row that does not answer may still be on its way. Radif says which: a
read that finds no row claims fresh only while the client is in step, and
then the row is absent. So the radif binding sets `Missing` on a fresh no
match. Out of step, and offline, the image stays a placeholder.

A click on an image shows the rule's pane. It writes the placement and a
new file, and the new values come back through the typed text.

## Pasting an image

A reader pastes an image file. The pasted image then loads the way a stored
one does. The only difference is that the bytes are already on the device.

The blob lives in the storage. It never lives in the editor or in the
atom. In the demo, it sits in a map in memory, under the record's id. With
radif, it sits in the client's blob store, `config.blobs`, under the
object's key. `client.bytes(~row, blob)` keeps the blob and answers the
value that the record's `bytes` field holds. The client uploads the blob
before the push that names it, and the push carries the value only.

```flow One pasted image, from the clipboard to the screen
@tilia/editor | reads the file from the clipboard and hands it to storage/binding
storage/binding | makes an image record, keeps the blob under its id, and returns an atom
@epure/editor | puts the atom in a display block, and the section is saved
app | draws the atom, as for a stored image
storage/binding | sets Uploading with the blob at once, then Ready once its bytes are stored
app | draws the blob from the first draw
```

- `paste(file)` makes the record and returns the atom at once. The editor
  never waits for the bytes or the save. The size and the bytes come
  after, and one upsert writes the row.
- `@epure/editor` gains one edit, `embed`. It puts an atom in a new display
  block after the block that holds the caret. An empty paragraph becomes the
  display block itself. `embed` knows no image and serves any embed: an
  image, a video, a quiz. Its cards are on the Operations page.

### The upload

The editor does not see the upload: the binding does. The pasted blob is
the image's `src` from the first draw, so the image shows before any byte
has left the device. It stays the `src` once the bytes are stored, so the
image never blinks. The binding releases the pasted blob when no atom
holds the row.

The binding follows the bytes with `client.transfers`. Radif says each
state on its way, `Upload(_)` or `Download(_)`, and the binding turns it
into `Uploading` or `Downloading` with its progress. The upload's last
state, `Done`, sets `Ready`. A file kept before a reload still uploads
after it, and `client.blob` answers it from the device, so the image
shows its file and its upload again.

Radif caches the files a client read, and the files it uploaded once
their push landed. A cached image answers at once, with no download.

A refused save starts the upload again. With radif, the client mints a new
object key, rewrites the record, and uploads again under that key. An
offline device uploads once it is back online. Nothing here is an error.
An image is local first, like the text around it.

### The description is generated

A pasted image has a title, the file's name, but no description yet. With
radif, the pasted image is a standing row of `Image` under the document,
since the section that shows it stands and a standing row references no
draft. Its required description is a generated name: `paste01` for the
first image the document holds, then the next number. The reader writes
a real one later. The row goes out in the same push as the section, so
radif never holds a section whose uses name a row it does not hold.

## The demo

The demo has no storage and no radif. It declares its own `image` rule, and
its `storage/binding` keeps the records and the blobs in memory. On a
paste, the binding reads the size from the decoded image and moves the
upload from 0 to 100 and on to `Ready` on a timer, so a
reader can watch the image travel. It stores nothing.

## What `storage/binding` offers

- `image(row)`: the image of a row, read from tilia. It changes whenever
  the row or its bytes change. The `image` rule draws it.
- `hold(row)`: keeps the image of a row until the release it answers runs.
  The release of the last holder lets the pasted blob go.
- `describe(text, ~title, ~description)`: writes the title and the
  description to the record. The rule's pane calls it.
- `paste(file)`: makes an image record from a file and returns its atom at
  once.

Radif already gives the binding what it stands on:

- the root classes `Document`, `Image` and `Section`, and the facets
  `Sized` and `Attached`;
- the compounds `Atom`, `Block`, `Use` and `Placement`, and the custom
  value of a format's name and a JSON value;
- `client.bytes`, which keeps a pasted blob until the push that names it
  lands, and `client.blob`, which answers the kept blob, the cached one,
  or the stored bytes;
- `client.transfers`, which says how far an upload or a download has gone,
  and what it waits for;
- one push that carries a pasted image's row and the section that shows it.


## Not yet

- Dropping an image with the mouse, and copying an image out.
- Pasting an image into another document. The record is copied under the
  new section, and its bytes are copied with it.
- A caption, in the atom's value.
- A video. Its record is a `Video`, and its value holds where one embed
  starts and ends.
- A removed image. Its record stays until a sweep removes it, and its bytes
  stay with the record.
