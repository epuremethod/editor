// What the steps of Images.feature and Conflict.feature share: the radif
// server that `server.mjs` starts, real clients over a memory kv, memory
// blobs and a memory cache, a network that each scenario can hold, and the
// waits a step makes for the state it names.

open RadifDb.App
open RadifDb.Data
open RadifDb.Wire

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
// reads. A read is a GET of a presigned address, and a part goes up to a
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
  mutable landed: int,
  mutable reads: int,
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

let opens = async (~network=?, ~memory=remembered()) => {
  let {base, session} = inject("radif")
  let client = await Client.make({
    base,
    token: session,
    kv: memory.kv,
    blobs: memory.blobs,
    cache: memory.cache,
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

