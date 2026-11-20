// What a package adds to the view: the core's blocks, and the rules that
// draw its atoms by format. A host joins the blocks of several packages with
// one merge. When two blocks name the same thing, the later blocks win.

type t = {...Editor.Blocks.t, rules?: dict<Rule.t>}

/** The core's part of the blocks, as `Page.read` takes it. */
let core = (blocks: t): Editor.Blocks.t => {
  colons: ?blocks.colons,
  kinds: ?blocks.kinds,
  formats: ?blocks.formats,
  notations: ?blocks.notations,
  shortcuts: ?blocks.shortcuts,
}

/** The blocks of several packages as one. The later blocks win a format that both draw. */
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
  }
}

/** The rules of the blocks, by format. */
let rules = (blocks: t) => blocks.rules->Option.getOr(Dict.make())
