// What a package adds to the view: the core's blocks, the rules that draw
// its atoms by format, and the marks of its code spans. A host joins the
// blocks of several packages with one merge. When two blocks name the same
// thing, the later blocks win.

/** A code span whose text starts with `prefix` draws with the class `code--<name>`. */
type mark = {prefix: string, name: string}

type t = {...Editor.Blocks.t, rules?: dict<Rule.t>, marks?: array<mark>}

// One mark for each prefix: the later blocks win.
let marksOf = (all: array<array<mark>>) =>
  all
  ->Array.flat
  ->Array.reduce([], (marks: array<mark>, mark) =>
    marks->Array.filter(held => held.prefix != mark.prefix)->Array.concat([mark])
  )

/** The core's part of the blocks, as `Page.read` takes it. */
let core = (blocks: t): Editor.Blocks.t => {
  colons: ?blocks.colons,
  kinds: ?blocks.kinds,
  formats: ?blocks.formats,
  notations: ?blocks.notations,
  shortcuts: ?blocks.shortcuts,
}

/** The blocks of several packages as one. The later blocks win a format that both draw, and a prefix of a code span that both mark. */
let merge = (all: array<t>): t => {
  let merged = Editor.Blocks.merge(all->Array.map(core))
  let rules = switch all->Array.filterMap(blocks => blocks.rules) {
  | [] => None
  | drawn => Some(Dict.fromArray(drawn->Array.flatMap(Dict.toArray)))
  }
  {
    colons: ?merged.colons,
    kinds: ?merged.kinds,
    formats: ?merged.formats,
    notations: ?merged.notations,
    shortcuts: ?merged.shortcuts,
    ?rules,
    marks: ?switch all->Array.filterMap(blocks => blocks.marks) {
    | [] => None
    | some => Some(marksOf(some))
    },
  }
}

/** The rules of the blocks, by format. */
let rules = (blocks: t) => blocks.rules->Option.getOr(Dict.make())
