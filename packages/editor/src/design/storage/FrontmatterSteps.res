open EpureVitest

// A file whose frontmatter an encoder reads. `encoder` is `json`, the
// core's own, or `lines`, a format of these steps: one `key = value` on
// each line, and a comment after `;`. `value` is what the frontmatter
// reads as, or `none`. `write` is a new value, and `written` the file
// with it.
type example = {
  encoder: string,
  file: string,
  value?: JSON.t,
  write?: dict<JSON.t>,
  written?: string,
}

let pair = /^(\w+) = (.*)$/

let spelt = (value: JSON.t) =>
  switch value {
  | String(text) => text
  | other => JSON.stringify(other)
  }

let keyOf = (line: string) =>
  RegExp.exec(pair, line)->Option.flatMap(found => found->Array.getUnsafe(1))

// It writes over the old text: a line whose value stays keeps its bytes,
// and so does a comment.
let lines: Frontmatter.encoder = {
  read: text => {
    let fields = Dict.make()
    text
    ->String.split("\n")
    ->Array.forEach(line =>
      switch RegExp.exec(pair, line) {
      | Some(found) =>
        switch (found->Array.getUnsafe(1), found->Array.getUnsafe(2)) {
        | (Some(key), Some(value)) =>
          fields->Dict.set(
            key,
            switch Frontmatter.json.read(value) {
            | Some((Number(_) | Boolean(_)) as read) => read
            | _ => String(value)
            },
          )
        | _ => ()
        }
      | None => ()
      }
    )
    Some(Object(fields))
  },
  write: (value, ~over) => {
    let fields = switch value {
    | Object(fields) => fields
    | _ => Dict.make()
    }
    let old = over == "" ? [] : over->String.split("\n")
    let kept = old->Array.filterMap(line =>
      switch keyOf(line) {
      | Some(key) => fields->Dict.get(key)->Option.map(value => `${key} = ${spelt(value)}`)
      | None => Some(line)
      }
    )
    let held = old->Array.filterMap(keyOf)
    let added =
      fields
      ->Dict.toArray
      ->Array.filterMap(((key, value)) =>
        held->Array.includes(key) ? None : Some(`${key} = ${spelt(value)}`)
      )
    [...kept, ...added]->Array.join("\n")
  },
}

given1("a frontmatter read through its encoder", (_on, example: example) => {
  let encoder = example.encoder == "lines" ? lines : Frontmatter.json
  let page = Page.read(example.file, ~kinds=[], ~blocks=Dict.make())
  switch example.value {
  | Some(String("none")) => expect(Frontmatter.read(page.front, encoder)).toEqual(None)
  | Some(Object(fields)) => expect(Frontmatter.read(page.front, encoder)).toEqual(Some(fields))
  | _ => ()
  }
  switch (example.write, example.written) {
  | (Some(value), Some(written)) =>
    expect(
      Page.write({...page, front: Frontmatter.write(page.front, encoder, value)}, page.section),
    ).toEqual(written)
  | _ => ()
  }
})
