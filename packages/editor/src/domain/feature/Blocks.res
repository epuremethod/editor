// What a package adds to the editor: its own `:::` blocks, its callout
// kinds, the formats and the notations of its atoms, and its shortcuts. A
// host joins the blocks of several packages with one merge. When two
// blocks name the same thing, the later blocks win.

/** A shorter spelling of an atom in a file: `$` and `$` for a formula in a line, or `$$` and `$$` for one that is a block. */
type notation = {format: string, start: string, end: string, block?: bool}

/** A callout kind, with the label the view draws. A removable kind draws a × that removes the callout. */
type kind = {name: string, label: string, removable?: bool}

type t = {
  /** The `:::` blocks, by name, with the format of their atom. */
  colons?: dict<string>,
  kinds?: array<kind>,
  /** The formats of an atom written `{{format value}}` in a line. */
  formats?: array<string>,
  notations?: array<notation>,
  shortcuts?: array<Shortcut.t>,
}

// A field the merge gives only when one of the blocks names it.
let joined = (all: array<t>, field: t => option<'a>, join: array<'a> => 'b): option<'b> =>
  switch all->Array.filterMap(field) {
  | [] => None
  | some => Some(join(some))
  }

let colonsOf = (all: array<dict<string>>) => {
  let colons = Dict.make()
  all->Array.forEach(named =>
    named->Dict.forEachWithKey((format, name) => colons->Dict.set(name, format))
  )
  colons
}

// A kind keeps the place of the first blocks that name it, and takes the
// label and the removable of the last.
let kindsOf = (all: array<array<kind>>) =>
  all->Array.reduce([], (kinds: array<kind>, more) =>
    more->Array.reduce(kinds, (kinds, kind) =>
      switch kinds->Array.findIndex(held => held.name == kind.name) {
      | -1 => kinds->Array.concat([kind])
      | at => kinds->Array.mapWithIndex((held, index) => index == at ? kind : held)
      }
    )
  )

let formatsOf = (all: array<array<string>>) =>
  all
  ->Array.flat
  ->Array.reduce([], (formats, format) =>
    formats->Array.includes(format) ? formats : formats->Array.concat([format])
  )

/** The blocks of several packages as one. The later blocks win a `:::` block or a kind that both name, and their shortcuts come first. */
let merge = (all: array<t>): t => {
  colons: ?joined(all, blocks => blocks.colons, colonsOf),
  kinds: ?joined(all, blocks => blocks.kinds, kindsOf),
  formats: ?joined(all, blocks => blocks.formats, formatsOf),
  notations: ?joined(all, blocks => blocks.notations, Array.flat),
  shortcuts: ?joined(all->Array.toReversed, blocks => blocks.shortcuts, Array.flat),
}

/** The shortcuts of the editor: the blocks' own, then the `:::` blocks, the markdown shortcuts and the callouts. The first that answers wins. */
let shortcuts = (blocks: t): array<Shortcut.t> =>
  [
    ...blocks.shortcuts->Option.getOr([]),
    Shortcut.colon(~colons=blocks.colons->Option.getOr(Dict.make())),
    ...Shortcut.markdown,
    Shortcut.callout(~kinds=blocks.kinds->Option.getOr([])->Array.map(kind => kind.name)),
  ]
