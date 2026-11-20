open EpureVitest
open World

// Steps for Merge.feature. Each scenario gives the three versions of one
// atom, and the steps ask the atom merge over the world's rules.

type versionRow = {
  version: string,
  format: string,
  value: string,
  uses?: string,
  placement?: string,
}
type mergedRow = {format: string, value: string, uses?: string, placement?: string}

let absent = "—"

// One version of the atom as a table row writes it, or none.
let heldOf = (id: string, ~format, ~value, ~uses, ~placement): option<Conflict.held> =>
  format == absent
    ? None
    : Some({
        atom: {
          id,
          format,
          value: valueOf(value),
          placement: placementOf(placement->Option.getOr("")),
        },
        uses: pairsOf(uses->Option.getOr(""))->Array.map(((slot, row)) => (id ++ "." ++ slot, row)),
      })

// A held atom as a test compares it: its placement and uses sorted.
let comparable = (held: Conflict.held) => (
  held.atom.id,
  held.atom.format,
  held.atom.value,
  sorted(held.atom.placement),
  held.uses->Array.toSorted(((a, _), (b, _)) => String.compare(a, b)),
)

given2("the versions of atom {string}", (on, id: string, table: array<array<string>>) => {
  let rules = rules(~records=Tilia.tilia(Dict.make()), ~paned=ref(None))
  let rows = toRecords(table)
  let version = name =>
    switch rows->Array.find((row: versionRow) => row.version == name) {
    | Some(row) =>
      heldOf(id, ~format=row.format, ~value=row.value, ~uses=row.uses, ~placement=row.placement)
    | None => panic(`The versions of atom ${id} have no ${name}`)
    }
  let merged = () =>
    Conflict.atom(~blocks={rules: rules})(
      ~original=version("before"),
      ~local=version("your edit"),
      ~current=version("section"),
    )

  on.step("atom {string} merges to", (_: string, table: array<array<string>>) =>
    switch (merged(), toRecords(table)) {
    | (Merged(Some(held)), [row: mergedRow]) =>
      let expected = heldOf(
        id,
        ~format=row.format,
        ~value=row.value,
        ~uses=row.uses,
        ~placement=row.placement,
      )
      expect(Some(comparable(held))).toEqual(expected->Option.map(comparable))
    | (Merged(Some(_)), _) => panic("A merged atom is one row")
    | (Merged(None), _) => panic(`Atom ${id} is removed`)
    | (Conflict, _) => panic(`Atom ${id} conflicts`)
    }
  )
  // The three versions as sections, one block that names the atom each.
  let sectionOf = (held: option<Conflict.held>): Editor.Section.t => {
    id: "s",
    blocks: [("a", `The empty set is open: {{${id}}}.`)],
    atoms: held->Option.mapOr([], held => [held.atom]),
    uses: held->Option.mapOr([], held => held.uses),
  }
  on.step("the merged section holds atom {string} as", (_: string, table: array<array<string>>) => {
    let merged = Editor.Merger.section(
      ~base=sectionOf(version("before")),
      ~local=sectionOf(version("your edit")),
      ~remote=sectionOf(version("section")),
      ~entries=Conflict.entries(~blocks={rules: rules}),
    )
    switch toRecords(table) {
    | [row: mergedRow] =>
      let expected = heldOf(
        id,
        ~format=row.format,
        ~value=row.value,
        ~uses=row.uses,
        ~placement=row.placement,
      )
      expect(
        sectionOf(Some({atom: merged.atoms->Array.getUnsafe(0), uses: merged.uses}))->Some,
      ).toEqual(expected->Option.map(held => sectionOf(Some(held))))
    | _ => panic("A merged atom is one row")
    }
  })
  on.step("atom {string} conflicts", (_: string) => expect(merged()).toEqual(Conflict))
  on.step("atom {string} is removed", (_: string) => expect(merged()).toEqual(Merged(None)))
})
