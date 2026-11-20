open EpureVitest
open World

// Steps for Blocks.feature. The view renders into jsdom with the blocks of
// several packages. Each row of the blocks adds to the blocks it numbers: a
// `:::` block as `name=format`, a callout kind as `name: Label`, and a rule
// that draws its format as a card that says what it draws.

type blocksRow = {blocks: string, colon: string, kind: string, format: string, draws: string}

@send external closest: (Dom.element, string) => Nullable.t<Dom.element> = "closest"

let card = (draws: string) =>
  Rule.make({
    data: {parse: Rule.string, encode: text => String(text)},
    view: {
      render: (_: Rule.shown<string>) => <span className="card"> {React.string(draws)} </span>,
    },
  })

let parted = (written: string, ~by: string) =>
  switch written->String.indexOf(by) {
  | -1 => panic(`${written} has no "${by}"`)
  | at => (
      written->String.slice(~start=0, ~end=at),
      written->String.slice(~start=at + by->String.length),
    )
  }

// The row added to its blocks.
let added = (blocks: Blocks.t, row: blocksRow): Blocks.t => {
  let colons = blocks.colons->Option.getOr(Dict.make())
  if row.colon != "" {
    let (name, format) = parted(row.colon, ~by="=")
    colons->Dict.set(name, format)
  }
  let kinds = switch row.kind {
  | "" => blocks.kinds->Option.getOr([])
  | written =>
    let (name, label) = parted(written, ~by=": ")
    blocks.kinds->Option.getOr([])->Array.concat([{Editor.Blocks.name, label}])
  }
  let rules = blocks.rules->Option.getOr(Dict.make())
  rules->Dict.set(row.format, card(row.draws))
  {colons, kinds, rules}
}

let blocksList = (table): array<Blocks.t> => {
  let numbered: array<(string, Blocks.t)> = []
  toRecords(table)->Array.forEach((row: blocksRow) =>
    switch numbered->Array.findIndex(((number, _)) => number == row.blocks) {
    | -1 => numbered->Array.push((row.blocks, added({}, row)))
    | at =>
      let (number, blocks) = numbered->Array.getUnsafe(at)
      numbered->Array.set(at, (number, added(blocks, row)))
    }
  )
  numbered->Array.map(((_, blocks)) => blocks)
}

given1("a section", (on, table: array<array<string>>) => {
  let section: ref<Editor.Section.t> = ref({
    Editor.Section.id: "s",
    blocks: blocksOf(table),
    atoms: [],
    uses: [],
  })
  let blocks = ref([])
  let storage: Editor.Section.storage = {
    sections: [],
    update: _ => (),
    merge: (~base as _, ~local as _, ~remote) => remote,
  }

  let built = ref(None)
  let container = () =>
    switch built.contents {
    | Some(container) => container
    | None =>
      let state = View.prepare(section.contents, ~blocks=blocks.contents)
      let container = render(on, <View state storage />)
      built := Some(container)
      container
    }
  let drawn = (selector: string) =>
    switch container()->querySelector(selector)->Nullable.toOption {
    | Some(element) => element
    | None => panic(`Nothing matches ${selector}`)
    }

  on.step("its atoms", (table: array<array<string>>) =>
    section := {...section.contents, atoms: atomsOf(table)}
  )
  on.step("blocks", (table: array<array<string>>) => blocks := blocksList(table))

  let draws = (id: string, card: string) =>
    expect(
      drawn(`[data-ref="${id}"]`)
      ->querySelector(".card")
      ->Nullable.toOption
      ->Option.map(textContent),
    ).toEqual(Some(card))
  on.step("atom {string} draws a states card", id => draws(id, "a states card"))
  on.step("atom {string} draws a plain card", id => draws(id, "a plain card"))
  on.step("atom {string} draws a schema card", id => draws(id, "a schema card"))
  on.step("callout {string} draws the label {string}", (id: string, label: string) =>
    expect(
      drawn(`#block-${id}`)
      ->closest(".callout")
      ->Nullable.toOption
      ->Option.flatMap(callout => callout->querySelector(".callout__label")->Nullable.toOption)
      ->Option.map(textContent),
    ).toEqual(Some(label))
  )
})
