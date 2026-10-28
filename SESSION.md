# Session

Step 1 of the session fills **Intention**, step 3 fills **Technical**. When
the session closes, any choice worth remembering is appended to
`DECISIONS.md` and this file is cleared back to exactly what you are
reading. See `CONTRIBUTING.md`.

## Intention

### Follow radif main: atoms as Custom values, rows through `uses`

Started 2026-10-28, asked by Anna through unicum. Radif main changed how a
section stores its atoms (commits 30949ac8, 24e6a8bd, 3a930647, store
format 6). `Section.atoms` is a list of `Custom` with a param: each entry
is an id, a pair of a format's name and a JSON value, and a param that
holds placement only. `Section.uses` is a keyed list of rows at `read`:
each entry's id is `<atom id>.<slot>`, and its value is the row. An atom
holds no row id. A File's bytes are written once, and no standing row
references a draft. `@radif/editor` no longer fits, and unicum's editor
screen needs it to.

Anna's decisions:

1. An atom crosses the port as its id, its format, its JSON value and its
   param. The type line goes.
2. A rule is found by the atom's format. An editor accepts every format. A
   format with no rule shows as missing, and its value is kept unchanged on
   save.
3. An atom holds no row id. A rule's widget knows its own slot names, and
   reads and writes its uses by key, `<atom id>.<slot>`. `@radif/editor`
   writes `Section.uses` from the atoms on each save. Deleting atom `p`
   drops every `p.*` use. The same row may stand under two keys.
4. No `Obj.magic`, no `%identity`, no `unknown` read back in new code. The
   cast-free `Rule.t` waits for a later stage unless this change needs it.

It serves unicum's editor screen, and every host of the editor that
stores sections in radif.

Answered by Anna on 2026-10-28: a pasted image is a standing Image row,
described `paste01`, `paste02` and on; `image` and `video` are radif's own
bare formats; `p.*` is dropped when the binding saves a section that no
longer holds `p`; the cast-free `Rule.t` waits for a later stage.

## Technical

The port, `@epure/editor`:

- `Section.atom` is `{id, format, value: JSON.t, param}`. `Section.t`
  gains `uses: array<(string, string)>`, each a key `<atom id>.<slot>` and
  a row id. `Storage.readAtom` and `writeAtom` and the type line go.
- `Doc.atom` is `{format, value: JSON.t, param}`, and `Doc.t` gains `uses`
  in the same form. The box edits a value that is a JSON string; its text
  is that string. `Edit.edit` writes a string value.
- `Edit.insert(~format, ~value)`, `Edit.embed(~format, ~value, ~uses)`
  with uses by slot, keyed under the minted atom id, and a new
  `Edit.use(~key, ~row)`, which keeps the block list. `Edit.paste` copies
  every `old.*` use to `new.*` beside the atom and its param.
- `Typed.typed` reports the uses that differ from the row, so a widget's
  use waits for the host's save as a param does. The core keeps a use
  whose atom is gone: the binding drops it.

The view, `@tilia/editor`:

- The rules dictionary is keyed by format. `Rule.atom` is `{id, mutable
  format, mutable value: JSON.t, param, uses: dict<string>}`, its uses by
  key, merged key by key like the param. `Rule.use(atom, slot)` reads
  `<id>.<slot>`. `change` is `{value?, param?, uses?}`, uses by key.
- An atom whose format has no rule draws `atom__missing` with the format's
  name, never enters the box, and its value passes through untouched.
- `View.pasted` is `{format, value, uses}`, uses by slot.
- A version in the conflict view is drawn from that version's section,
  uses included, so a use that differs shows above its atom.

The binding, `@radif/editor`:

- `Sections.port` reads `let (format, value) = entry.value` and the
  record's `uses`; `written` writes atoms as `placed<custom>`, and `uses`
  from the section's uses whose atom the section still holds.
- `merge` keeps a local use changed since the last write, as it keeps an
  atom.
- `Images.paste` makes a standing Image described by the next `pasteNN`
  among the images under the document, and answers `{format: "image",
  value: "", uses: [("src", id)]}`. The loader reads `Rule.use(atom,
  "src")`.

Rejected: the uses inside each atom on the port. Anna's port carries an
atom as its format, value and param; uses cross beside them. Rejected: the
core dropping a use with its atom. Undo will find the atom and its uses
waiting (EDITOR.md, "An embed and its row have separate lifetimes").
