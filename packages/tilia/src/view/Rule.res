// What the host knows about one format of atom: how its value parses and
// encodes, the live atom it starts from, how it loads, how it draws and,
// optionally, its own editor. An atom names its rule by its format. The
// placement is the editor's, the same for every format, and a rule
// receives it read.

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

// A change from a rule's editor: a new value, a new placement, new uses by
// key, or any of them.
type change<'v> = {value?: 'v, placement?: Placement.t, uses?: dict<string>}

type rule<'v, 'live> = {
  parse: JSON.t => result<'v, string>,
  encode: 'v => JSON.t,
  first: (atom, 'v) => 'live,
  // The setup of a tilia source: it runs again when a value it read
  // changes, and receives the previous live atom. Without a loader, the
  // live atom is `first` of the current value.
  loader?: (atom, 'v, 'live, 'live => unit) => unit,
  render: ('live, ~value: 'v, ~placement: Placement.t, ~display: bool) => React.element,
  // A read-only editor opens and shows as always, and changes nothing.
  editor?: (
    atom,
    'live,
    ~value: 'v,
    ~placement: Placement.t,
    ~readonly: bool,
    ~onChange: change<'v> => unit,
    ~onClose: unit => unit,
  ) => React.element,
  // Called when the atom's id leaves the section, to release what the
  // rule holds for it.
  leave?: atom => unit,
  // The editor draws where the atom draws, in the text, instead of under
  // it. What happens inside the atom is then the editor's.
  inPlace?: bool,
}

// A change as the section takes it: the value encoded, and the placement
// written over the stored object.
type edit = {value?: JSON.t, placement?: dict<JSON.t>, uses?: dict<string>}

// One atom held by its rule: the live atom and the rule's types stay
// inside these closures.
type held = {
  draw: (~display: bool) => React.element,
  editor: option<
    (~readonly: bool, ~onChange: edit => unit, ~onClose: unit => unit) => React.element,
  >,
  leave: unit => unit,
}

// A rule with its types hidden, so that one dict holds the rules of every
// format. `parses` says whether a value is one the rule draws, `editable`
// whether the rule has its own editor, and `inPlace` whether that editor
// draws in the text.
type t = {
  hold: atom => held,
  parses: JSON.t => bool,
  editable: bool,
  inPlace: bool,
}

type box<'live> = {live: option<'live>}

let invalid = (atom: atom) => <span className="atom__invalid"> {React.string(atom.format)} </span>

let make = (rule: rule<'v, 'live>): t => {
  let hold = (atom: atom): held => {
    let first = switch rule.parse(atom.value) {
    | Ok(value) => Some(rule.first(atom, value))
    | Error(_) => None
    }
    let box = Tilia.tilia({
      live: Tilia.source(first, (previous, set) =>
        switch rule.parse(atom.value) {
        | Ok(value) =>
          switch (rule.loader, previous) {
          | (Some(loader), Some(previous)) => loader(atom, value, previous, live => set(Some(live)))
          | (Some(loader), None) =>
            loader(atom, value, rule.first(atom, value), live => set(Some(live)))
          | (None, _) => set(Some(rule.first(atom, value)))
          }
        | Error(_) => set(None)
        }
      ),
    })
    let parsed = () =>
      switch (rule.parse(atom.value), box.live) {
      | (Ok(value), Some(live)) => Some((value, live))
      | _ => None
      }
    let edit = (change: change<'v>): edit => {
      value: ?(change.value->Option.map(rule.encode)),
      placement: ?(
        change.placement->Option.map(placement => Placement.write(atom.placement, placement))
      ),
      uses: ?change.uses,
    }
    {
      draw: (~display) =>
        switch parsed() {
        | Some((value, live)) =>
          rule.render(live, ~value, ~placement=Placement.read(atom.placement), ~display)
        | None => invalid(atom)
        },
      editor: rule.editor->Option.map(editor =>
        (~readonly, ~onChange, ~onClose) =>
          switch parsed() {
          | Some((value, live)) =>
            editor(
              atom,
              live,
              ~value,
              ~placement=Placement.read(atom.placement),
              ~readonly,
              ~onChange=change => onChange(edit(change)),
              ~onClose,
            )
          | None => React.null
          }
      ),
      leave: () => rule.leave->Option.forEach(leave => leave(atom)),
    }
  }
  {
    hold,
    parses: value => rule.parse(value)->Result.isOk,
    editable: rule.editor->Option.isSome,
    inPlace: rule.editor->Option.isSome && rule.inPlace->Option.getOr(false),
  }
}
