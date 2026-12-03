// What the host knows about one format of atom, in two parts. Its data
// parses and encodes the value. Its view draws the atom, and may give an
// editor and a pane, each a React component. An atom names its rule by its
// format. The placement is the editor's, the same for every format, and a
// rule receives it read.

// The atom as the editor holds it: one tilia object for each atom id,
// written in place by every change. Its uses are the rows it shows, by key,
// `<atom id>.<slot>`.
type atom = {
  id: string,
  mutable format: string,
  mutable value: JSON.t,
  placement: dict<JSON.t>,
  uses: dict<string>,
}

// The key of an atom's use in a slot its rule names.
let key = (atom: atom, slot: string) => atom.id ++ "." ++ slot

// The row an atom shows in a slot, if it has one.
let use = (atom: atom, slot: string) => atom.uses->Dict.get(key(atom, slot))

// A value that is a JSON string, such as a formula's source.
let string = (value: JSON.t): result<string, string> =>
  switch value {
  | String(text) => Ok(text)
  | _ => Error("The value is not a string")
  }

// A change from a rule's editor or pane: a new value, a new placement, new
// uses by key, or any of them.
type change<'v> = {value?: 'v, placement?: Placement.t, uses?: dict<string>}

// What a rule knows of its value, with no drawing in it. `merge` takes a
// value both sides changed differently; without it, such a value
// conflicts.
type data<'v> = {
  parse: JSON.t => result<'v, string>,
  encode: 'v => JSON.t,
  merge?: (~original: 'v, ~local: 'v, ~remote: 'v) => Merge.merged<'v>,
}

// A rule's merge on stored values. A value the rule refuses conflicts.
type merger = (~original: JSON.t, ~local: JSON.t, ~remote: JSON.t) => Merge.merged<JSON.t>

let merger = (data: data<'v>): option<merger> =>
  data.merge->Option.map(merge =>
    (~original, ~local, ~remote) =>
      switch (data.parse(original), data.parse(local), data.parse(remote)) {
      | (Ok(original), Ok(local), Ok(remote)) =>
        switch merge(~original, ~local, ~remote) {
        | Merged(value) => Merge.Merged(data.encode(value))
        | Conflict => Conflict
        }
      | _ => Conflict
      }
  )

// The props of a rule's drawing.
type shown<'v> = {atom: atom, value: 'v, placement: Placement.t, display: bool}

// The props of a rule's editor. `onLeave` gives the caret back to the
// text, after the atom.
type edited<'v> = {
  atom: atom,
  value: 'v,
  placement: Placement.t,
  display: bool,
  onChange: change<'v> => unit,
  onLeave: unit => unit,
}

// The props of a rule's pane. `onChange` is missing when the person may
// only read.
type paned<'v> = {
  atom: atom,
  value: 'v,
  placement: Placement.t,
  onChange: option<change<'v> => unit>,
  onLeave: unit => unit,
}

// How a rule draws its atom. The editor draws in place of the drawing
// where the person may edit. The pane draws for the selected atom.
type view<'v> = {
  render: React.component<shown<'v>>,
  editor?: React.component<edited<'v>>,
  pane?: React.component<paned<'v>>,
}

type rule<'v> = {data: data<'v>, view: view<'v>}

// A change as the section takes it: the value encoded, and the placement
// written over the stored object.
type edit = {value?: JSON.t, placement?: dict<JSON.t>, uses?: dict<string>}

// A rule with its type hidden, so that one dict holds the rules of every
// format. `merge` is missing when the rule has none. `editor` and `pane`
// answer nothing when the rule has none, or refuses the atom's value.
type t = {
  parses: JSON.t => bool,
  merge: option<merger>,
  editable: bool,
  paned: bool,
  render: (atom, ~display: bool) => React.element,
  editor: (
    atom,
    ~display: bool,
    ~onChange: edit => unit,
    ~onLeave: unit => unit,
  ) => option<React.element>,
  pane: (atom, ~onChange: option<edit => unit>, ~onLeave: unit => unit) => option<React.element>,
}

let invalid = (atom: atom) => <span className="atom__invalid"> {React.string(atom.format)} </span>

let make = (rule: rule<'v>): t => {
  let edit = (atom: atom, change: change<'v>): edit => {
    value: ?(change.value->Option.map(rule.data.encode)),
    placement: ?(
      change.placement->Option.map(placement => Placement.write(atom.placement, placement))
    ),
    uses: ?change.uses,
  }
  let parsed = (atom: atom) => rule.data.parse(atom.value)->Result.mapOr(None, value => Some(value))
  {
    parses: value => rule.data.parse(value)->Result.isOk,
    merge: merger(rule.data),
    editable: rule.view.editor->Option.isSome,
    paned: rule.view.pane->Option.isSome,
    render: (atom, ~display) =>
      switch parsed(atom) {
      | Some(value) =>
        React.createElement(
          rule.view.render,
          {atom, value, placement: Placement.read(atom.placement), display},
        )
      | None => invalid(atom)
      },
    editor: (atom, ~display, ~onChange, ~onLeave) =>
      switch (rule.view.editor, parsed(atom)) {
      | (Some(editor), Some(value)) =>
        Some(
          React.createElement(
            editor,
            {
              atom,
              value,
              placement: Placement.read(atom.placement),
              display,
              onChange: change => onChange(edit(atom, change)),
              onLeave,
            },
          ),
        )
      | _ => None
      },
    pane: (atom, ~onChange, ~onLeave) =>
      switch (rule.view.pane, parsed(atom)) {
      | (Some(pane), Some(value)) =>
        Some(
          React.createElement(
            pane,
            {
              atom,
              value,
              placement: Placement.read(atom.placement),
              onChange: onChange->Option.map(onChange => change => onChange(edit(atom, change))),
              onLeave,
            },
          ),
        )
      | _ => None
      },
  }
}
