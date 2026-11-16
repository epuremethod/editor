// The three-way merges that draw nothing and that the core does not hold:
// a placement field by field. The merge of a value whole and of a text are
// the core's, named here for the rules that use them.

open Editor

type merged<'v> = Merger.merged<'v> = Merged('v) | Conflict

let whole = Merger.whole

let text = Merger.text

// Each field merges whole. A field a side does not hold is missing there,
// and a missing result removes the field.
let placement = (~original: dict<JSON.t>, ~local: dict<JSON.t>, ~remote: dict<JSON.t>): merged<
  dict<JSON.t>,
> => {
  let keys =
    [original, local, remote]
    ->Array.flatMap(Dict.keysToArray)
    ->Array.reduce([], (keys, key) => keys->Array.includes(key) ? keys : keys->Array.concat([key]))
  keys->Array.reduce(Merged(Dict.make()), (merged, key) =>
    switch merged {
    | Conflict => Conflict
    | Merged(into) =>
      switch whole(
        ~original=original->Dict.get(key),
        ~local=local->Dict.get(key),
        ~remote=remote->Dict.get(key),
      ) {
      | Merged(Some(value)) =>
        into->Dict.set(key, value)
        Merged(into)
      | Merged(None) => Merged(into)
      | Conflict => Conflict
      }
    }
  )
}
