// What the steps of Images.feature, Conflict.feature and Uses.feature
// share: the radif server that `server.mjs` starts, real clients over a
// memory kv, memory blobs and a memory cache, a network that each scenario
// can hold, the waits a step makes for the state it names, and how a table
// writes an atom.

open RadifDb.App
open RadifDb.Data
open RadifDb.Wire
open Editor

type radif = {base: string, session: string}
@module("vitest") external inject: string => radif = "inject"

let raise = message => JsError.throwWithMessage(message)

let outcome = (run: Reply.outcome<'a> => unit): promise<'a> =>
  Promise.make((resolve, reject) =>
    run({ok: resolve, error: refusal => reject(JsError.make(Radif.Refusal.text(refusal.reason)))})
  )

let found = (run: Reply.find<'a> => unit): promise<option<'a>> =>
  Promise.make((resolve, reject) =>
    run({
      found: value => resolve(Some(value)),
      missing: () => resolve(None),
      error: refusal => reject(JsError.make(Radif.Refusal.text(refusal.reason))),
    })
  )

let settle = ms => Promise.make((resolve, _) => setTimeout(() => resolve(), ms)->ignore)

// Whether a client is in step with everything it composed landed: what a
// step waits for after a write. The client's hook says its state at once.
let synced = (client: Client.t) => {
  let now = ref(false)
  let {cancel} = client.state(state =>
    now :=
      switch state {
      | Client.Synced => true
      | _ => false
      }
  )
  cancel()
  now.contents
}

// A step waits for the state it names, up to a bound. The expect after it
// says what stood.
let until = async (check: unit => bool) => {
  let rec wait = async left =>
    if !check() && left > 0 {
      await settle(20)
      await wait(left - 1)
    }
  await wait(250)
}

// The network of one of Ben's clients. It counts the pushes and the object
// reads, and keeps the ids of the rows each push carries. A read is a GET
// of a presigned address, and a part goes up to a
// presigned address that names its number. While `holding` is set, it holds every read of an object, and
// `halving` makes a read report half its body received and hold the rest.
// It can hold the parts sent, after reporting half of each, hold the
// pushes once a part has gone up, and refuse the first part, holding the
// parts after it. An upload waits behind the push of its row, so the push
// held after a part is the one that names the file.
type network = {
  network: Network.t,
  mutable holding: bool,
  mutable halving: bool,
  mutable held: array<unit => unit>,
  mutable sendingHalf: bool,
  mutable holdingParts: bool,
  mutable refusing: bool,
  mutable holdingPushes: bool,
  mutable parked: array<unit => unit>,
  mutable parts: int,
  mutable pushes: int,
  mutable carried: array<array<Radif.id>>,
  mutable landed: int,
  mutable reads: int,
}

// The ids of the rows a push's body carries.
let rowsOf = (body: option<Network.body>): array<Radif.id> =>
  switch body {
  | Some(Text(text)) =>
    switch JSON.parseOrThrow(text) {
    | Object(fields) =>
      switch fields->Dict.get("entities") {
      | Some(Array(entities)) =>
        entities->Array.filterMap(json => Store.entityOfJson(json)->Result.mapOr(None, Gate.idOf))
      | _ => []
      }
    | _ => []
    }
  | _ => []
  }

let networked = () => {
  let rec self = {
    network: (href, init, reply) => {
      let object = href->String.includes("X-Amz-Signature=")
      let part = init.method_ == Some("PUT") && href->String.includes("partNumber=")
      let read = object && init.method_->Option.getOr("GET") == "GET"
      let pushing = href->String.includes("/push")
      if pushing {
        self.pushes = self.pushes + 1
        self.carried->Array.push(rowsOf(init.body))
      }
      if read {
        self.reads = self.reads + 1
      }
      if part {
        self.parts = self.parts + 1
      }
      let send = () =>
        PlatformNetwork.network(
          href,
          init,
          {
            ...reply,
            received: (done, total) =>
              if !self.halving {
                reply.received(done, total)
              },
            found: answer => {
              if pushing && answer.ok {
                self.landed = self.landed + 1
              }
              if read && self.halving {
                let size = answer.body->TypedArray.length->Int.toFloat
                reply.received(size /. 2.0, size)
                self.held->Array.push(() => {
                  reply.received(size, size)
                  reply.found(answer)
                })
              } else {
                reply.found(answer)
              }
            },
          },
        )
      if read && self.holding {
        self.held->Array.push(send)
      } else if part && self.refusing {
        self.refusing = false
        self.holdingParts = true
        reply.found(Network.answer(403, "refused"))
      } else if part && self.sendingHalf {
        let size = Network.size(init.body)
        reply.sent(size /. 2.0, size)
        self.parked->Array.push(send)
      } else if part && self.holdingParts {
        self.parked->Array.push(send)
      } else if pushing && self.holdingPushes && self.parts > 0 {
        self.parked->Array.push(send)
      } else {
        send()
      }
    },
    holding: false,
    halving: false,
    held: [],
    sendingHalf: false,
    holdingParts: false,
    refusing: false,
    holdingPushes: false,
    parked: [],
    parts: 0,
    pushes: 0,
    carried: [],
    landed: 0,
    reads: 0,
  }
  self
}

// What a device keeps across a reload: its kv, the files it keeps until
// their push lands, and the files it cached.
type memory = {kv: Kv.t, blobs: Blobs.t, cache: Blobs.t}

let remembered = () => {
  kv: MemoryKv.make().kv,
  blobs: MemoryBlobs.make().blobs,
  cache: MemoryBlobs.make().blobs,
}

// The formula's rule: its text, drawn as it is, merged word by word.
let latex = TiliaEditor.Rule.make({
  data: {parse: TiliaEditor.Rule.string, encode: text => String(text), merge: Sections.prose},
  view: {
    render: ({value}: TiliaEditor.Rule.shown<string>) =>
      <span className="math"> {React.string(value)} </span>,
  },
})

let opens = async (~network=?, ~memory=remembered()) => {
  let {base, session} = inject("radif")
  let client = await Client.make({
    base,
    token: session,
    kv: memory.kv,
    blobs: memory.blobs,
    cache: memory.cache,
    merges: Sections.merges(~rules=Dict.fromArray([("latex", latex)])),
    ?network,
  })
  let binding = RadifTilia.make(~client, ~clock=SystemClock.make())
  (client, binding)
}

let loaded = loadable =>
  switch loadable {
  | Radif.Loaded({data}) => Some(data)
  | _ => None
  }

let personalOf = async (client: Client.t, binding: RadifTilia.t) => {
  let read = () =>
    binding.load(Radif.under(RadifStore.Personal.klass)(client.actor))
    ->loaded
    ->Option.flatMap(personals => personals->Array.get(0))
  await until(() => read()->Option.isSome)
  switch read() {
  | Some(personal) => personal.entity.id
  | None => raise("Ben's client reaches no Personal node")
  }
}

// Pairs as a table writes them, in order: `src=r42, alt=r43`.
let pairsOf = (written: string): array<(string, string)> =>
  written
  ->String.split(", ")
  ->Array.filter(pair => pair != "")
  ->Array.map(pair =>
    switch pair->String.indexOf("=") {
    | -1 => raise(`Pairs are key=value, not ${pair}`)
    | at => (pair->String.slice(~start=0, ~end=at), pair->String.slice(~start=at + 1))
    }
  )

// A value as a table writes it: JSON when it starts with `{` or `[`, a
// string otherwise.
let valueOf = (written: string): JSON.t =>
  written->String.startsWith("{") || written->String.startsWith("[")
    ? JSON.parseOrThrow(written)
    : String(written)

// A value as a cell shows it: a string as it is, any other value as JSON.
let shownValue = (value: JSON.t) =>
  switch value {
  | String(text) => text
  | other => JSON.stringify(other)
  }

// A placement as a table or a step writes it: a JSON object,
// `{"width": "50%"}`, or pairs, `float=right, width=50%`, where a whole
// number is a number.
let placementOf = (written: string): dict<JSON.t> =>
  switch written->String.startsWith("{") {
  | true =>
    switch JSON.parseOrThrow(written) {
    | Object(placement) => placement
    | _ => raise(`A placement is a JSON object, not ${written}`)
    }
  | false =>
    pairsOf(written)
    ->Array.map(((key, value)) => (
      key,
      switch Int.fromString(value) {
      | Some(number) if Int.toString(number) == value => JSON.Number(Int.toFloat(number))
      | _ => JSON.String(value)
      },
    ))
    ->Dict.fromArray
  }

let sorted = (entries: dict<'a>) =>
  entries->Dict.toArray->Array.toSorted(((a, _), (b, _)) => String.compare(a, b))

@new external encoder: unit => {"encode": string => Uint8Array.t} = "TextEncoder"
@new external blob: (array<Uint8Array.t>, {"type": string}) => Blobs.blob = "Blob"

// The bytes of a file, by its name.
let bytesOf = (name: string) => encoder()["encode"](`the bytes of ${name}`)

// The document with the given blocks' lines in place of theirs.
let lined = (doc: Doc.t, blocks: array<Section.block>): Doc.t => {
  let section = Storage.write(doc, ~id="")
  let next = Storage.read({
    ...section,
    blocks: section.blocks->Array.map(((id, line)) => (
      id,
      blocks->Array.find(((other, _)) => other == id)->Option.mapOr(line, ((_, line)) => line),
    )),
  })
  {...next, selection: None}
}
