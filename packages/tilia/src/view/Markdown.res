// One markdown text a host keeps and saves whole, with no drawing in it:
// the view's state, the watch, the pause, and the frontmatter as a value.
// `MarkdownField` draws it, and a host opens it as it is to read the text,
// to write it at once, or to change the frontmatter from its own widgets.
//
// The text is a page: a block nobody edited keeps its bytes. The
// frontmatter text is the one source of its value. A change to the value
// writes that text through the encoder, and the text is read again into
// the value, in place.
//
// A new text from the host merges with what the host has not received.
// The base is the text the host names, the one the new text was made
// over, or else the text last given or received. The blocks merge as the
// core merges a section. The frontmatter merges key by key, and is written
// over the new text's frontmatter, so its comments and spaces stay.

open Editor

// What the host knows about its text, read once when the engine is made:
// its callout kinds with their labels, its own `:::` blocks, the formats
// and the notations of its atoms, its rules and its shortcuts.
type options = {
  kinds?: array<(string, string)>,
  blocks?: dict<string>,
  formats?: array<string>,
  notations?: array<Page.notation>,
  rules?: dict<Rule.t>,
  shortcuts?: array<Shortcut.t>,
}

type holder<'front> = {mutable value: option<'front>}

type t<'front> = {
  state: View.state,
  storage: Section.storage,
  kinds: array<(string, string)>,
  opaque: dict<string>,
  encoder: Frontmatter.encoder,
  // The frontmatter as its encoder reads it, a tilia object. Empty when
  // the text has none, or when it does not read.
  json: dict<JSON.t>,
  // The host's value, a tilia object: what its parser answers.
  front: holder<'front>,
  // The whole text as it stands.
  text: unit => string,
  // A new text from the host, merged with the changes the host has not
  // received, which it then receives after the pause. `base` is the text
  // the new text was made over, by default the text last given or
  // received. A block that stays keeps its id.
  land: (string, ~base: string=?) => unit,
  // Whether the text holds a change the host has not received.
  unsaved: unit => bool,
  // Gives the host the text now.
  flush: unit => unit,
  // Watches again after a close.
  start: unit => unit,
  // Gives the host a waiting text and stops the watch and the pause.
  close: unit => unit,
}

type held = {
  mutable page: Page.t,
  // The frontmatter with its fences, as the text holds it now.
  mutable front: string,
  // The text last given or received, its section and its frontmatter.
  mutable written: string,
  mutable base: Section.t,
  mutable baseFront: string,
  mutable waiting: option<timeoutId>,
  mutable stops: option<unit => unit>,
  // The two values as they were when the frontmatter was last read.
  mutable wasJson: string,
  mutable wasValue: string,
}

// The fields of `source` in `target`, in place: a key that keeps its value
// is not written, so its readers do not run.
let patch: ('a, 'b) => unit = %raw(`(target, source) => {
  for (const key of Object.keys(target)) if (!(key in source)) delete target[key]
  for (const key of Object.keys(source)) {
    if (JSON.stringify(target[key]) !== JSON.stringify(source[key])) target[key] = source[key]
  }
}`)

let isObject: 'a => bool = %raw(`value => value !== null && typeof value === "object" && !Array.isArray(value)`)
let copy: 'a => 'a = %raw(`value => JSON.parse(JSON.stringify(value))`)
let spelt = value => JSON.stringifyAny(value)->Option.getOr("")

// The keys of `value` that changed since `was`, written into `next`.
let moved: (dict<JSON.t>, 'a, string) => unit = %raw(`(next, value, was) => {
  const before = was === "" ? {} : JSON.parse(was) || {}
  for (const key of Object.keys(value)) {
    if (JSON.stringify(value[key]) !== JSON.stringify(before[key])) next[key] = JSON.parse(JSON.stringify(value[key]))
  }
}`)

let make = (
  ~markdown: string,
  ~onChange: string => unit,
  ~options: options={},
  ~pause: int=300,
  ~encoder: Frontmatter.encoder=Yaml.encoder,
  ~front as parser: option<JSON.t => option<'front>>=?,
  ~default: option<'front>=?,
): t<'front> => {
  let kinds = options.kinds->Option.getOr([])
  let opaque = options.blocks->Option.getOr(Dict.make())
  let names = kinds->Array.map(Pair.first)
  let rules = options.rules->Option.getOr(Dict.make())
  let prepared = ref(None)
  let taken = id =>
    prepared.contents->Option.mapOr(false, state => {
      let doc = View.doc(state)
      Doc.block(doc, id)->Option.isSome || doc.atoms->Dict.has(id)
    })
  let read = (text, ~base=?) =>
    Page.read(
      text,
      ~kinds=names,
      ~blocks=opaque,
      ~formats=?options.formats,
      ~notations=?options.notations,
      ~base?,
      ~mint=?base->Option.map(_ => View.fresh(taken)),
    )
  let page = read(markdown)
  // A page's rows keep the file's spelling, such as `*open*`, and the editor
  // writes its own, `_open_`. A merge compares the three sides in the
  // editor's spelling, so a block nobody edited is unchanged on each side.
  let rewritten = (page: Page.t) => Storage.write(Storage.read(page.section), ~id=page.section.id)
  let state = View.prepare(
    page.section,
    ~rules,
    ~shortcuts=options.shortcuts->Option.getOr(
      names == []
        ? Shortcut.markdown
        : Shortcut.markdown->Array.concat([Shortcut.callout(~kinds=names)]),
    ),
  )
  prepared := Some(state)
  let storage = Port.silent(~rules)
  let held = {
    page,
    front: page.front,
    written: markdown,
    base: rewritten(page),
    baseFront: page.front,
    waiting: None,
    stops: None,
    wasJson: "",
    wasValue: "",
  }
  let json: dict<JSON.t> = Tilia.tilia(Dict.make())
  let value: holder<'front> = Tilia.tilia({value: None})

  // The frontmatter text, read into the two values.
  let reads = () => {
    let fields = Frontmatter.read(held.front, encoder)
    let next: option<'front> = switch (fields, parser, default) {
    | (Some(fields), Some(parser), _) => parser(Object(copy(fields)))
    | (Some(_), None, _) => Some(Obj.magic(json))
    | (None, _, Some(default)) if held.front == "" => Some(copy(default))
    | _ => None
    }
    Tilia.batch(() => {
      patch(
        json,
        switch (fields, next) {
        | (Some(fields), _) => fields
        | (None, Some(next)) if held.front == "" && isObject(next) => copy(Obj.magic(next))
        | _ => Dict.make()
        },
      )
      switch (value.value, next) {
      | (Some(now), Some(next)) if isObject(now) && isObject(next) =>
        if Obj.magic(now) !== Obj.magic(next) {
          patch(now, next)
        }
      | (None, None) => ()
      | (_, next) => value.value = next
      }
    })
    held.wasJson = spelt(json)
    held.wasValue = spelt(value.value)
  }
  reads()

  let shown = () => Storage.write(View.doc(state), ~id=held.page.section.id)
  // When every block is an empty paragraph, only those the text holds are
  // written: the paragraph a click makes in an empty field is not an edit.
  let text = () => {
    let section = shown()
    Page.write(
      {...held.page, front: held.front},
      section.blocks->Array.every(((_, row)) => row == "")
        ? {
            ...section,
            blocks: section.blocks->Array.filter(((id, _)) => held.page.blocks->Dict.has(id)),
          }
        : section,
    )
  }
  let cancel = () => {
    held.waiting->Option.forEach(clearTimeout)
    held.waiting = None
  }
  let tell = () => {
    cancel()
    let text = text()
    if text != held.written {
      held.written = text
      held.base = shown()
      held.baseFront = held.front
      onChange(text)
    }
  }
  let later = () =>
    if pause <= 0 {
      tell()
    } else {
      cancel()
      held.waiting = Some(setTimeout(tell, pause))
    }

  // A change to a value is an edit of the frontmatter text.
  let changes = () => {
    let nowJson = spelt(json)
    let nowValue = spelt(value.value)
    if nowJson != held.wasJson || nowValue != held.wasValue {
      let next: dict<JSON.t> = copy(json)
      switch value.value {
      | Some(now) if isObject(now) && Obj.magic(now) !== Obj.magic(json) =>
        moved(next, now, held.wasValue)
      | _ => ()
      }
      held.front = Frontmatter.write(held.front, encoder, next)
      reads()
      later()
    }
  }

  let start = () =>
    if held.stops == None {
      let doc = Tilia.watch(() => View.doc(state), _ => later())
      let values = Tilia.watch(() => (spelt(json), spelt(value.value)), _ => changes())
      held.stops = Some(
        () => {
          doc()
          values()
        },
      )
    }
  start()

  // The frontmatter of a new text, merged with the local one over the
  // base. A frontmatter that one side changed alone takes that side's text.
  // When both changed it, a key takes the value of the side that changed
  // it, and a key both changed keeps the local value. When a side does not
  // read, the remote text stays.
  let frontOf = (~remote) =>
    if held.front == held.baseFront {
      remote
    } else if remote == held.baseFront {
      held.front
    } else {
      switch (
        Frontmatter.read(held.baseFront, encoder),
        Frontmatter.read(held.front, encoder),
        Frontmatter.read(remote, encoder),
      ) {
      | (Some(base), Some(local), Some(theirs)) =>
        let merged = Dict.make()
        let keys = Array.concat(Dict.keysToArray(theirs), Dict.keysToArray(local))
        keys->Array.forEach(key =>
          if !(merged->Dict.has(key)) {
            let (was, mine, other) = (
              base->Dict.get(key),
              local->Dict.get(key),
              theirs->Dict.get(key),
            )
            let kept = mine == was ? other : mine
            kept->Option.forEach(value => merged->Dict.set(key, value))
          }
        )
        merged == theirs ? remote : Frontmatter.write(remote, encoder, merged)
      | _ => remote
      }
    }

  let land = (markdown, ~base as named: option<string>=?) =>
    if markdown != held.written {
      cancel()
      named->Option.forEach(named => {
        let page = read(named, ~base=shown())
        held.base = rewritten(page)
        held.baseFront = page.front
      })
      let base = held.base
      let page = read(markdown, ~base)
      held.page = page
      held.front = frontOf(~remote=page.front)
      held.written = markdown
      held.base = rewritten(page)
      held.baseFront = page.front
      View.land(
        state,
        {...storage, merge: (~base as _, ~local, ~remote) => storage.merge(~base, ~local, ~remote)},
        held.base,
      )->ignore
      reads()
      if text() != markdown {
        later()
      }
    }

  {
    state,
    storage,
    kinds,
    opaque,
    encoder,
    json,
    front: value,
    text: () => {
      changes()
      text()
    },
    land,
    unsaved: () => {
      changes()
      text() != held.written
    },
    flush: () => {
      changes()
      tell()
    },
    start,
    close: () => {
      changes()
      if held.waiting != None {
        tell()
      }
      held.stops->Option.forEach(stops => stops())
      held.stops = None
    },
  }
}
