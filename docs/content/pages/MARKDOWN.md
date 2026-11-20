# Markdown

A writer edits a page of this site in the browser, while minidoc serves the
site in dev mode. The page's markdown file becomes a document. The editor
edits its sections. The dev server writes the file back, and the file stays
the source. This page says how a file becomes sections and atoms, how the
sections become a file again, and how the file is written.

```flow One edit, from the file to the file
read | the file becomes a frontmatter, one section, blocks and atoms
edit | the editor applies acts to the section
write | the section becomes markdown, atoms included
post | the browser sends the whole file to the dev server
save | the dev server writes the file, and minidoc rebuilds the site
```

The browser does the whole conversion. The dev server receives text that is
already markdown, and writes it. It reads no block and no atom.

## Reading a file

`Page.read` of `@epure/editor` takes the text of a file and gives one section.
A file is a frontmatter and a body. The frontmatter is the text between the two
`---` lines at the top. `Page` keeps it as text and writes it back as it was.
The section below says how it is read and edited.

The reader gives each line a shape. It knows a short list of shapes, and it
does not apply all the CommonMark block rules.

| Markdown | In the model |
| --- | --- |
| a paragraph, over several lines | a paragraph, its lines joined by a space |
| `#`, `##` or `###` and a title | a heading at that level |
| `- ` and its text, over several lines | an item |
| a fence that closes | a code block |
| `::: ` and a kind, closed, with blocks the reader holds | a callout: its start and the blocks in it |
| a GitHub table with its outer bars | a header block, and one block for each row |
| `{{`format value`}}` in a text, for a format the host names | an inline atom of that format |
| a notation of the host in a text, such as `$` and `$` | an inline atom of the notation's format |
| a block notation of the host, such as `$$` and `$$` | an atom of the notation's format, in a display |
| other double braces in a text | text |
| a fence or a `:::` block that the host names | an atom of the host's format, in a display |
| a blank line past the one that parts two blocks | an empty paragraph |
| any other lines | an atom of type markdown, in a display |

The last row keeps the editor honest. Lines of a shape that the reader does not
know stay whole, as the source of an atom. A quote, a numbered or nested list, a
`####` title, HTML, a `$$` block and a link definition are such lines. Nothing
in a file is lost or rewritten because the editor does not know it.

One blank line parts two blocks and is no block. Each other blank line is an
empty paragraph, so a writer sees the space they left. One blank line also
parts the first block from the frontmatter, and the first block of a callout
from its start. With nothing above them or no block under them, at the top of
a file with no frontmatter or at its end, every blank line is an empty
paragraph. Blank lines before a callout's closing `:::` are no block. A line
that holds only spaces is a blank line, and keeps its spaces. A code block, an
opaque block and an atom keep the blank lines inside them. One blank line
between two items keeps one list. A paste makes no block of a blank line.

A host gives `~blocks`, the blocks of each of its packages, and the reader
merges them. When two blocks name the same thing, the later blocks win. Their
`kinds` are callouts, which the editor draws in place. Their `colons` are
their own `:::` blocks, each name with the format of the block: `::: states`
is one block of that format, with its exact source. A `:::` block of another
name stays whole, as markdown. A fence is always code. minidoc declares every
block it draws, its drawings included, and its plan in a format of its own.
Its rule draws the markdown type too.

Blocks also name `formats` and `notations`. `{{`latex \pi`}}` in a line is
an inline atom when `latex` is one of the formats. Its value runs to the end
of the first run of closing braces, across the ends of lines and across empty
lines. A `}}` in a code block does not close it. With no close in the rest of
the file, its start is text. A notation is a format, a start, an end, and whether it is a
block. The longest start wins. An inline notation is tight and on one line. A
backslash makes a delimiter text, code keeps its text, and a start with no end
is text. With no format and no notation, a file reads as before.

An atom's id is minted when the file is read. It never goes into the file. The
host gives `~mint` for the ids. With `~base`, the section the file was written
from, a block that stays keeps its id, and so does an atom whose format and
value stay.

## Writing a file

`Page.write` takes the section and gives the text of the file. A block that no
act touched writes the lines it was read from, byte for byte. So an edit changes
the lines of the blocks it touched, and a diff of the file shows only them.

An edited paragraph, item or title keeps its line breaks after the same words. A
word that would start another block does not start a line. An edited code block,
callout start or table row writes its row. A new block follows one blank line. A
new item directly follows an item, and a new row directly follows a row. An
empty paragraph writes one blank line and takes none before it. A removed one
takes its blank line with it.

An inline atom that did not change is written as the file spelled it. A new
or changed one is written in the first notation that can hold its value, or
as `{{`format value`}}`. A display atom is written between the delimiters of
its block notation. A text that would read as an atom takes a backslash. A
page read from an empty text writes a section that has no file yet.

Reading a file and writing it back with no act gives the same bytes. The tests
of minidoc check this on every page of its documentation.

## The frontmatter

`Frontmatter` of `@epure/editor` reads the frontmatter that `Page` keeps, and
writes it again. It knows the fences and no format. The host injects an
encoder, `{read, write}`: `read` turns the text into JSON, and `write` turns a
value back into text, over the old text. The value is a map, or nothing. The
core holds a JSON encoder. The Frontmatter cards of the Operations page show
these rules.

`@tilia/editor` adds the rest. `Yaml` is its default encoder. A write changes
only the bytes of a changed value, so a comment, the order of the keys and the
spaces stay. `Markdown` is an engine with no React. It takes the text, the
host's `onChange`, an encoder, a parser and a default. It exposes the
frontmatter as a tilia object, `json`, and the parser's answer as
`front.value`. A write to either is an edit: the host receives the whole text
after the same pause as a typed letter. A frontmatter the parser refuses gives
no value and stays as it was. A default stands for a missing frontmatter, and
the first change writes it.

A new text from the host, such as the file after it changed on disk, lands
through `land`. It merges with the changes the host has not received yet.
The base is the text last given or received. A host whose save was refused
names the base instead, the last text it saved, so the refused changes stay.
The blocks merge as the core merges a section: by key, and their texts by
words. The frontmatter merges key by key, and the merged value is written
over the new text's frontmatter, so its comments and spaces stay. Where both
sides changed one place, the person's change stays. The host then receives
the merged text after the pause.

`MarkdownField` draws its own engine, or one the host made. With its fields
on, it shows `FrontFields` above the text: one field for each key, by the kind
of its value. A text, a number, a date and a yes or no each have a field. A
list or a map shows as its YAML, and is not changed there. A host may turn the
fields off and draw the value itself. minidoc's page editor reads the file
with `Page` alone, so it still keeps the frontmatter as text.

## Saving in dev mode

The dev build adds one script to the page and names the page's file on the
article. The published site gets neither.

The script asks the dev server for the file's text, reads it into sections,
and draws the editor in place of the rendered article. It fetches the file
rather than reading the page. The page is already rendered, and its
templates are already filled.

The storage binding keeps the whole file. On `update`, it puts the changed
sections in their places, writes the file, and posts it. It posts a short
time after the last act, and at once when the page loses focus. The post
carries the file's path, its text, and a digest of the text it replaced.

The dev server writes the file only under the site's content folder, only a
markdown file, and only when the file on disk still has the digest the post
names. Otherwise it answers with a conflict and the text on disk.

A write changes a watched file, so minidoc rebuilds the site and tells every
open tab to reload. The tab that wrote must not reload, or the writer loses
the caret. Minidoc's reload message should name the files that changed. A
tab that edits a file skips a reload when that file is the only change and
its text matches the file on disk. It reloads for any other change, such as an
edited fixture.

## What minidoc needs

Minidoc's dev server serves files and one reload stream. It answers no post.
It needs two small, general additions.

- A request handler that a site passes to `dev`. The editor's site uses it
  to answer the read and the post. Minidoc stays free of the editor.
- A reload message that names the changed files.

## Not yet

- Editing the frontmatter in minidoc's page editor.
- Quotes, numbered and nested lists as blocks the editor edits.
- A merge with a file that changed on disk while the page was open, in
  minidoc's page editor. The `Markdown` engine merges a new text now. The
  page editor does not use it yet.
- Ids kept across reloads in minidoc's page editor. `Page.read` takes a base now.
- Editing on the published site.
