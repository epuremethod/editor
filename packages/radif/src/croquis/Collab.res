open RadifDb.App
open RadifDb.Data
open Radif.Query
open Editor

// Two people, one document: the croquis. The page opens a radif client on
// the session in its address and mounts today's `@tilia/editor` over the
// document's first section. The founder finds or makes the document under
// their Personal node, with one section attached to it, and invites every
// other member to edit the document. A member joins through the Domain's
// link in the address, signing in with a name, an email and the code
// `radif dev` prints, waits for the offer, accepts it onto their Personal node,
// and edits the same section. Every read goes through `@radif/tilia`, rows
// and edges, so what the page shows moves as the client's rows do: the
// documents under the person's Personal node are one live list, and the
// sections attached to its first are another. Every act writes a copy of the record; the binding
// folds what comes back, own write or other device, onto the live record,
// and a watch on it lands the fold on the blocks it changed, and on no
// other.

@val @scope(("window", "location")) external search: string = "search"
type params
@new external params: string => params = "URLSearchParams"
@send external asked: (params, string) => Nullable.t<string> = "get"

let session = params(search)->asked("radif-session")->Nullable.toOption
let link = params(search)->asked("radif-link")->Nullable.toOption

// The session stays in the address and never in local storage, so two tabs
// are two people. A link is spent by its redeem, so the address takes the
// session it answered before the page opens on it.
@val @scope(("window", "history"))
external replaceState: (Nullable.t<string>, string, string) => unit = "replaceState"

let outcome = (run: Reply.outcome<'a> => unit): promise<'a> =>
  Promise.make((resolve, reject) =>
    run({ok: resolve, error: refusal => reject(JsError.make(Radif.Refusal.text(refusal.reason)))})
  )

type request = {method: string, headers: dict<string>, body: string}
type response = {ok: bool}
@send external text: response => promise<string> = "text"
@val external fetch: (string, request) => promise<response> = "fetch"

// The client has no verb for a Membership: the server writes the row and
// its edges. A path is the ids from the Account to the node it names.
let path = (ids: array<Radif.id>) => JSON.Array(ids->Array.map(id => JSON.String(id)))

let steward = async (~token=?, route, body: array<(string, JSON.t)>) => {
  let headers = [("Content-Type", "application/json")]
  token->Option.forEach(token => headers->Array.push(("Authorization", token)))
  let response = await fetch(
    `/_radif/${route}`,
    {
      method: "POST",
      headers: Dict.fromArray(headers),
      body: JSON.stringify(JSON.Object(Dict.fromArray(body))),
    },
  )
  let answer = await response->text
  if !response.ok {
    JsError.throwWithMessage(answer)
  }
  JSON.parseOrThrow(answer)
}

let named = (answer: JSON.t, field) =>
  answer
  ->JSON.Decode.object
  ->Option.flatMap(fields => fields->Dict.get(field))
  ->Option.flatMap(JSON.Decode.string)

let listed = loadable =>
  switch loadable {
  | Radif.Loaded({data}) => data
  | _ => []
  }

let loaded = loadable =>
  switch loadable {
  | Radif.Loaded({data}) => Some(data)
  | _ => None
  }

// Where the person stands: their own Inbox and Personal node, under their
// Account, and the Domain the Personal node reaches, at `admin` for the
// founder and `read` for a member who redeemed its link. `None` while the
// reads load.
type standing = {domain: Radif.id, founder: bool, inbox: Radif.id, personal: Radif.id}

let standing = (binding: RadifTilia.t, ~account) => {
  let inboxes = binding.load(Radif.under(RadifStore.Inbox.klass)(account))
  let personals = binding.load(Radif.under(RadifStore.Personal.klass)(account))
  switch (inboxes, personals) {
  | (Loaded({data: inboxes}), Loaded({data: personals})) =>
    switch (inboxes->Array.get(0), personals->Array.get(0)) {
    | (Some(inbox), Some(personal)) =>
      let personal = personal.entity.id
      let edges = binding.edges(Some(Edge.From(personal)))
      let domains = binding.load(Radif.under(RadifStore.Domain.klass)(personal))
      switch (edges, domains) {
      | (Loaded({data: edges}), Loaded({data: domains})) =>
        switch domains->Array.get(0) {
        | Some(domain) =>
          Some(
            Ok({
              domain: domain.entity.id,
              founder: edges->Array.some(edge =>
                edge.to == domain.entity.id && edge.level == Radif.Access.admin
              ),
              inbox: inbox.entity.id,
              personal,
            }),
          )
        | None => Some(Error("the Personal node reaches no Domain"))
        }
      | _ => None
      }
    | _ => Some(Error("the client reaches no Inbox or Personal node"))
    }
  | _ => None
  }
}

let opening: array<Radif.entry<string>> = [
  {id: "a", value: "# Open sets"},
  {
    id: "b",
    value: "A **topology** on a set X is a collection τ of subsets of X, called _open sets_, such that:",
  },
  {id: "c", value: "The empty set and X itself are open."},
  {
    id: "d",
    value: "Any union of open sets is open, and any finite intersection of open sets is open.",
  },
  {id: "e", value: "The pair {{f1}} is the first axiom, and alone it is a display:"},
  {id: "f", value: ":: {{f1}}"},
]

let openingAtoms: array<Radif.placed<string>> = [
  {
    id: "f1",
    value: "math\n\\emptyset \\in \\tau \\quad\\text{and}\\quad X \\in \\tau",
    param: Dict.make(),
  },
]

let save = (client: Client.t, section: RadifStore.Section.t) =>
  outcome(reply => client.upsert([RadifStore.Section.record(section)], reply))

// The founder's first document, under their Personal node, and its one
// section under it and attached to it.
let opened = (client: Client.t, standing: standing) => {
  let document = RadifStore.Document.make(
    client.context,
    ~under=standing.personal,
    ~document={extension: "course"},
    ~titled={title: "Open sets"},
  )
  let section = RadifStore.Section.make(
    client.context,
    ~under=document.entity.id,
    ~section={blocks: opening, atoms: openingAtoms},
    ~attached={parents: [{id: document.entity.id, value: "a", param: Dict.make()}]},
  )
  outcome(reply =>
    client.upsert(
      [RadifStore.Document.record(document), RadifStore.Section.record(section)],
      reply,
    )
  )
}

// The sections attached to a document, in their position under it. The
// back-query along `attached.parents` answers no section today, so the
// sections are read under the document, where the croquis makes them, and
// kept when they are attached to it.
let sections = (binding: RadifTilia.t, ~document: Radif.id) =>
  switch binding.load(Radif.under(RadifStore.Section.klass)(document)) {
  | Loaded({claim, data}) =>
    let data =
      data->Array.filter(section =>
        section.attached.parents->Array.some(parent => parent.id == document)
      )
    let position = (section: RadifStore.Section.t) =>
      section.attached.parents
      ->Array.find(parent => parent.id == document)
      ->Option.mapOr("", parent => parent.value)
    Radif.Loaded({
      claim,
      data: data->Array.toSorted((a, b) => String.compare(position(a), position(b))),
    })
  | other => other
  }

// ── the port ────────────────────────────────────────────────────────────

let port = (section: RadifStore.Section.t): Section.t => {
  id: section.entity.id,
  blocks: section.section.blocks->Array.map(entry => (entry.id, entry.value)),
  atoms: section.section.atoms->Array.map(({id, value, param}): Section.atom => {
    id,
    text: value,
    param,
  }),
}

let written = (section: RadifStore.Section.t, port: Section.t): RadifStore.Section.t => {
  ...section,
  section: {
    blocks: port.blocks->Array.map(((id, value)): Radif.entry<string> => {id, value}),
    atoms: port.atoms->Array.map(({id, text, param}): Radif.placed<string> => {
      id,
      value: text,
      param,
    }),
  },
}

// ── the types ───────────────────────────────────────────────────────────

type katexOptions = {displayMode: bool, throwOnError: bool}
@module("katex") external renderToString: (string, katexOptions) => string = "renderToString"

let math = TiliaEditor.Rule.make({
  param: TiliaEditor.Rule.raw,
  first: atom => atom,
  render: (atom, ~param as _, ~display) =>
    <span
      className="math"
      dangerouslySetInnerHTML={{
        "__html": renderToString(atom.text, {displayMode: display, throwOnError: false}),
      }}
    />,
})

// The size a pasted file decodes to.
type bitmap = {width: int, height: int}
@val external createImageBitmap: TiliaEditor.Browser.file => promise<bitmap> = "createImageBitmap"
let measure = async file => {
  let {width, height} = await createImageBitmap(file)
  (width, height)
}

// The formula, and the image over the document's binding.
let rules = (images: Images.t) =>
  Dict.fromArray([
    ("math", math),
    (
      "image",
      TiliaEditor.Rule.make(
        TiliaEditor.Image.rule(
          ~loader=images.loader,
          ~leave=images.leave,
          ~replace=file => images.paste(file)->Option.map(pasted => pasted.text),
        ),
      ),
    ),
  ])

// ── the page ────────────────────────────────────────────────────────────

// Where a member's Membership of the document stands. A declined,
// withdrawn, expired or left Membership has ended.
type joining = Invited | Joined | Ended

// Another member of the Domain, as the founder sees them: their Inbox and
// the path to it, the name the Domain's book gives them, and where their
// Membership stands, if any.
type other = {inbox: Radif.id, way: array<Radif.id>, name: string, joining: option<joining>}

type opened = {
  client: Client.t,
  /** The session, which a Steward operation carries. */
  token: string,

  standing: standing,
  /** The document the section is attached to: what the founder shares. */
  document: RadifStore.Document.t,
  /** Images pasted into the document, and the loader of every image. */
  images: Images.t,
  state: TiliaEditor.View.state,
  /** The other members, read by the founder alone. */
  others: array<other>,
  /** The live record the binding hands out: every fold lands on it. */
  section: RadifStore.Section.t,
  mutable storage: Section.storage,
  mutable synced: bool,
  mutable saved: int,
  /** Deliveries naming the section. */
  mutable received: int,
  /** Blocks a delivery changed on screen. */
  mutable changed: int,
  /** Deliveries that met this device's own write still in its outbox: the
      client answers the outbox's row, so the fold changes nothing. */
  mutable skipped: int,
  /** Typed text that nothing wrote yet. */
  mutable pending: bool,
  /** The pause: restarted by every act, fires when the person stops. */
  mutable quiet: option<timeoutId>,
  /** The cap: started by the first unsaved change, restarted by nothing. */
  mutable cap: option<timeoutId>,
  /** Blocks a fold left alone because they had changed here since the
      last write. */
  mutable held: int,
}

// A save goes out when the person pauses for one second, and no later
// than one second after the first unsaved change, and at once when the
// page loses the person: blur, the tab hidden, the page going away.
let pause = 1_000
let atMost = 1_000

@val @scope("window") external onWindow: (string, unit => unit) => unit = "addEventListener"
@val @scope("document") external onDocument: (string, unit => unit) => unit = "addEventListener"
@val @scope("document") external hidden: bool = "hidden"

// ── the arrival ─────────────────────────────────────────────────────────

// A block or an atom changed here since the last write keeps the local
// one: what arrived is older than what the person typed, and the next write
// carries it. Anything else takes what arrived. One made here and not yet
// written, such as the atom of a paste into an empty paragraph, stays after
// the one it follows here.
let merge = (~base: Section.t, ~local: Section.t, ~remote: Section.t): Section.t => {
  let keep = (base, local, remote, ~key) => {
    let find = (entries, id) => entries->Array.find(entry => key(entry) == id)
    let merged = remote->Array.map(entry =>
      switch (find(base, key(entry)), find(local, key(entry))) {
      | (Some(was), Some(here)) if was != here => here
      | _ => entry
      }
    )
    local->Array.forEachWithIndex((entry, index) =>
      if find(base, key(entry)) == None && find(remote, key(entry)) == None {
        let before = local->Array.slice(~start=0, ~end=index)->Array.findLast(previous =>
          find(merged, key(previous)) != None
        )
        let at = switch before {
        | Some(previous) => merged->Array.findIndex(other => key(other) == key(previous)) + 1
        | None => 0
        }
        merged->Array.splice(~start=at, ~remove=0, ~insert=[entry])
      }
    )
    merged
  }
  {
    id: remote.id,
    blocks: keep(base.blocks, local.blocks, remote.blocks, ~key=((id, _)) => id),
    atoms: keep(base.atoms, local.atoms, remote.atoms, ~key=(atom: Section.atom) => atom.id),
  }
}

// ── the people ──────────────────────────────────────────────────────────

// The other members, read off the Domain's address book: one Contact a
// person who redeemed the Domain's link, naming their Author and the Inbox
// where Memberships reach them, and the way to it. A Contact the founder
// typed a name into names no Inbox yet. The target reaches every
// Membership under it, so the founder reads the one each member's Author
// joined through. The edge from the member's Inbox to a pending Membership
// never reaches the founder, so a pending Membership names nobody here:
// while one stands, every member who has not joined reads as invited.
let joining = (memberships: array<RadifStore.Membership.t>) => {
  let stands = state => memberships->Array.some(row => row.membership.state == state)
  if stands("accepted") {
    Some(Joined)
  } else if stands("pending") {
    Some(Invited)
  } else if memberships->Array.length > 0 {
    Some(Ended)
  } else {
    None
  }
}

let others = (
  binding: RadifTilia.t,
  standing: standing,
  ~actor: Radif.id,
  ~author: Radif.id,
  ~document: Radif.id,
) => {
  let memberships = binding.load(Radif.under(RadifStore.Membership.klass)(document))->listed
  let unclaimed = memberships->Array.some(row =>
    row.membership.state == "pending" && row.joined->Option.isNone
  )
  binding.load(Radif.under(RadifStore.AddressBook.klass)(standing.domain))
  ->listed
  ->Array.flatMap(book =>
    binding.load(Radif.under(RadifStore.Contact.klass)(book.entity.id))
    ->listed
    ->Array.filterMap(contact =>
      switch contact.contact.inbox {
      | Some(inbox) if contact.contact.subject != author =>
        Some({
          inbox,
          way: [actor, standing.personal, standing.domain, book.entity.id, contact.entity.id, inbox],
          name: contact.contact.name,
          joining: switch memberships
          ->Array.filter(row =>
            row.joined->Option.mapOr(false, joined => joined.by == contact.contact.subject)
          )
          ->joining {
          | (None | Some(Ended)) as joining => unclaimed ? Some(Invited) : joining
          | joining => joining
          },
        })
      | _ => None
      }
    )
  )
}

// A pending Membership standing in the person's Inbox, and who wrote it.
// A Membership carries no title, and the document stays out of reach
// until the person accepts.
type offer = {membership: Radif.id, from: string}

let offers = (binding: RadifTilia.t, standing: standing) =>
  binding.edges(Some(Edge.From(standing.inbox)))
  ->listed
  ->Array.filter(edge => edge.level == Radif.Access.read)
  ->Array.filterMap(edge => binding.load(RadifStore.Membership.one->at(edge.to))->loaded)
  ->Array.filter(row => row.membership.state == "pending")
  ->Array.map(row => {
    membership: row.entity.id,
    from: binding.load(RadifStore.Author.one->at(row.entity.author))
    ->loaded
    ->Option.mapOr("an offer to edit", author => `${author.titled.title} offers a document`),
  })

// ── the editing ─────────────────────────────────────────────────────────

let editing = (
  client: Client.t,
  ~token,
  binding: RadifTilia.t,
  standing: standing,
  document: RadifStore.Document.t,
  first: RadifStore.Section.t,
) => {
  let images = Images.make(~client, ~binding, ~document=document.entity.id, ~measure)
  let self = Tilia.tilia({
    client,
    token,
    standing,
    document,
    images,
    state: TiliaEditor.View.prepare(port(first), ~rules=rules(images)),
    others: Tilia.computed(() =>
      standing.founder
        ? others(
            binding,
            standing,
            ~actor=client.actor,
            ~author=client.context.author,
            ~document=document.entity.id,
          )
        : []
    ),
    section: first,
    storage: {sections: [], update: _ => (), merge: (~base as _, ~local as _, ~remote) => remote},
    synced: false,
    saved: 0,
    received: 0,
    changed: 0,
    skipped: 0,
    pending: false,
    quiet: None,
    cap: None,
    held: 0,
  })
  let flush = () =>
    if self.pending {
      self.pending = false
      self.quiet->Option.forEach(clearTimeout)
      self.cap->Option.forEach(clearTimeout)
      self.quiet = None
      self.cap = None
      TiliaEditor.View.save(self.state, self.storage)
    }
  let storage: Section.storage = {
    sections: [port(first)],
    update: sections =>
      sections->Array.forEach(changed =>
        if changed.id == self.section.entity.id {
          save(client, written(self.section, changed))
          ->Promise.thenResolve(() => self.saved = self.saved + 1)
          ->Promise.ignore
        }
      ),
    merge,
  }
  self.storage = storage
  onWindow("blur", flush)
  onWindow("pagehide", flush)
  onDocument("visibilitychange", () =>
    if hidden {
      flush()
    }
  )
  let _ = client.synced(synced => self.synced = synced)
  // The binding folds every answer onto the live record, own write or
  // other device, before any hook hears the delivery. The watch reads the
  // record's blocks and atoms, so it runs on a fold that moved one of them
  // and lands the fold on the view.
  let _ = Tilia.watch(
    () => port(self.section),
    section => {
      let held = TiliaEditor.View.typed(self.state).blocks->Array.length
      let changed = TiliaEditor.View.land(self.state, self.storage, section)
      self.changed = self.changed + changed->Array.length
      self.held = self.held + held
    },
  )
  // Typed text starts the pause and the cap; a save clears it.
  let _ = Tilia.watch(
    () => TiliaEditor.View.typed(self.state),
    typed =>
      if typed.blocks->Array.length > 0 || typed.atoms->Array.length > 0 {
        self.pending = true
        self.quiet->Option.forEach(clearTimeout)
        self.quiet = Some(setTimeout(flush, pause))
        if self.cap == None {
          self.cap = Some(setTimeout(flush, atMost))
        }
      },
  )
  // The deliveries are counted, and nothing else is done with them here.
  let _ = client.receives(delivery => {
    delivery.entities->Array.forEach(arrival =>
      if Radif.recordId(Radif.unpack(arrival.remote)) == self.section.entity.id {
        self.received = self.received + 1
        if arrival.edit->Option.isSome {
          self.skipped = self.skipped + 1
        }
      }
    )
  })
  self
}

let invite = (opened: opened, other: other) =>
  steward(
    ~token=opened.token,
    "membership",
    [
      ("path", path([opened.client.actor, opened.standing.personal, opened.document.entity.id])),
      ("inbox_path", path(other.way)),
      ("level", JSON.String("edit")),
    ],
  )
  ->Promise.thenResolve(_ => ())
  ->Promise.ignore

// ── the screens ─────────────────────────────────────────────────────────

// What the page shows: the join form on a code, the wait on a session that
// holds no section yet, the editor once one stands.
type waiting = {client: Client.t, token: string, standing: standing, offers: array<offer>}

type screen =
  | Opening
  | Joining(string)
  | Waiting(waiting)
  | Editing(opened)
  | Failed(string)

type page = {mutable screen: screen, mutable browse: option<Browse.t>}

let page = Tilia.tilia({screen: Opening, browse: None})

let failed = error =>
  page.screen = Failed(
    error->JsExn.fromException->Option.flatMap(JsExn.message)->Option.getOr("unknown"),
  )

// Where the person stands, the documents under their Personal node, and
// the sections attached to the first, as the binding answers them: the
// founder's own document, and the one an accepted offer lands there.
type held = {
  standing: option<result<standing, string>>,
  documents: Radif.loadable<array<RadifStore.Document.t>>,
  sections: Radif.loadable<array<RadifStore.Section.t>>,
}

@val external later: (unit => unit, int) => unit = "setTimeout"

// The page is the one exposed port. `radif dev` names its bucket by its own
// address, which the browser cannot reach from another origin, so an
// object's address goes through the page's proxy, as the client's requests
// do. The bucket checks a signature against its own address, so it still
// holds.
let bucket = %re("/^http:\/\/127\.0\.0\.1:\d+\//")
let network: Network.t = (href, init, reply) =>
  PlatformNetwork.network(href->String.replaceRegExp(bucket, "/_radif/"), init, reply)

// One browser database a session, as the board keeps it.
let open_ = async (token: string) => {
  let indexed = await outcome(reply => IndexedDbKv.make(~name=`radif:${token}`, reply))
  let client = await Client.make({
    base: "/_radif",
    token,
    kv: indexed.kv,
    blobs: indexed.blobs,
    cache: indexed.cache,
    network,
  })
  let binding = RadifTilia.make(~client, ~clock=SystemClock.make())
  page.browse = Some(Browse.make(~actor=client.actor, ~binding))
  let held = Tilia.carve(({derived}) => {
    standing: derived(_ => standing(binding, ~account=client.actor)),
    documents: derived(self =>
      switch self.standing {
      | Some(Ok(standing)) =>
        binding.load(Radif.under(RadifStore.Document.klass)(standing.personal))
      | _ => NotSet
      }
    ),
    sections: derived(self =>
      switch self.documents {
      | Loaded({data}) =>
        switch data->Array.get(0) {
        | Some(document) => sections(binding, ~document=document.entity.id)
        | None => NotSet
        }
      | _ => NotSet
      }
    ),
  })
  // The screen follows the lists: the first section of the first document
  // opens the editor on it; no document opens the wait, and the founder
  // makes one. The move runs off the tracked read, so what the editor reads
  // is not observed here.
  let making = ref(false)
  let _ = Tilia.observe(() =>
    switch (held.standing, held.documents, held.sections, page.screen) {
    | (_, _, _, Editing(_) | Failed(_)) => ()
    | (Some(Error(message)), _, _, _) => later(() => page.screen = Failed(message), 0)
    | (_, NoData({reason: Failed({refusal})}), _, _)
    | (_, _, NoData({reason: Failed({refusal})}), _) =>
      later(() => page.screen = Failed(Radif.Refusal.text(refusal.reason)), 0)
    | (Some(Ok(standing)), Loaded({data: documents}), sections, screen) =>
      switch (documents->Array.get(0), sections, screen) {
      | (Some(document), Loaded({data}), _) =>
        switch data->Array.get(0) {
        | Some(first) =>
          later(
            () =>
              page.screen = Editing(editing(client, ~token, binding, standing, document, first)),
            0,
          )
        | None => ()
        }
      | (Some(_), _, _) => ()
      | (None, _, _) if standing.founder =>
        if !making.contents {
          making := true
          later(
            () =>
              opened(client, standing)
              ->Promise.catch(error => {
                failed(error)
                Promise.resolve()
              })
              ->Promise.ignore,
            0,
          )
        }
      | (None, _, Waiting(_)) => ()
      | (None, _, _) =>
        let waiting = Tilia.tilia({
          client,
          token,
          standing,
          offers: Tilia.computed(() => offers(binding, standing)),
        })
        later(() => page.screen = Waiting(waiting), 0)
      }
    | _ => ()
    }
  )
}

let accept = (waiting: waiting, offer: offer) =>
  steward(
    ~token=waiting.token,
    "accept",
    [
      ("membership", JSON.String(offer.membership)),
      ("path", path([waiting.client.actor, waiting.standing.personal])),
    ],
  )
  ->Promise.thenResolve(_ => ())
  ->Promise.catch(error => {
    failed(error)
    Promise.resolve()
  })
  ->Promise.ignore

// The link is spent by two `POST /redeem`s. The first, with a name and an
// email, has the server send a sign-in code; the second, with the code,
// answers the person's session, which is theirs from here on.
let redeem = (~link, ~name, ~email, ~code=?) =>
  steward(
    "redeem",
    Array.concat(
      [
        ("link", JSON.String(link)),
        ("name", JSON.String(name)),
        ("email", JSON.String(email)),
      ],
      code->Option.mapOr([], code => [("code", JSON.String(code))]),
    ),
  )

let join = async (~link, ~name, ~email, ~code) => {
  switch (await redeem(~link, ~name, ~email, ~code))->named("session") {
  | Some(token) =>
    replaceState(Nullable.null, "", `?radif-session=${token}`)
    await open_(token)
  | None => JsError.throwWithMessage("the redeem answers no session")
  }
}

module Status = {
  @react.component
  let make = (~opened: opened) => {
    TiliaReact.useTilia()
    <p className="status">
      {React.string(
        (opened.synced ? "in step" : "out of step") ++
        ` · saved ${opened.saved->Int.toString}` ++
        ` · received ${opened.received->Int.toString}` ++
        ` · changed ${opened.changed->Int.toString}` ++
        ` · held ${opened.held->Int.toString}` ++
        ` · skipped ${opened.skipped->Int.toString}` ++ (
          opened.pending ? " · unsaved" : ""
        ),
      )}
    </p>
  }
}

// The founder's side of the share: one line a member, one button to offer
// the document at `edit`, and where the member's Membership stands.
module Others = {
  @react.component
  let make = (~opened: opened) => {
    TiliaReact.useTilia()
    <ul className="others">
      {opened.others
      ->Array.map(other =>
        <li key=other.inbox>
          {React.string(other.name)}
          {switch other.joining {
          | None | Some(Ended) =>
            <button onClick={_ => invite(opened, other)}> {React.string("invite to edit")} </button>
          | Some(Invited) => React.string(" · invited")
          | Some(Joined) => React.string(" · edits")
          }}
        </li>
      )
      ->React.array}
    </ul>
  }
}

module Editor = {
  @react.component
  let make = (~opened: opened) =>
    <main>
      <h1> {React.string(opened.document.titled.title)} </h1>
      <TiliaEditor.View state=opened.state storage=opened.storage paste=opened.images.paste />
      <Status opened />
      {opened.standing.founder ? <Others opened /> : React.null}
    </main>
}

// A member's wait: the offers standing in their Inbox, each with one button.
module Wait = {
  @react.component
  let make = (~waiting: waiting) => {
    TiliaReact.useTilia()
    let {offers} = waiting
    <main>
      <p className="status">
        {React.string(offers->Array.length == 0 ? "waiting for an invitation" : "invited")}
      </p>
      <ul className="others">
        {offers
        ->Array.map(offer =>
          <li key=offer.membership>
            {React.string(offer.from)}
            <button onClick={_ => accept(waiting, offer)}>
              {React.string("accept")}
            </button>
          </li>
        )
        ->React.array}
      </ul>
    </main>
  }
}

// The join form: a name and an email, then the sign-in code the server
// sent. The link is the address's.
module Join = {
  @react.component
  let make = (~link) => {
    let (name, setName) = React.useState(() => "")
    let (email, setEmail) = React.useState(() => "")
    let (code, setCode) = React.useState(() => "")
    let (sent, setSent) = React.useState(() => false)
    let typed = (set, event) => set(_ => ReactEvent.Form.target(event)["value"])
    let joining = event => {
      ReactEvent.Form.preventDefault(event)
      let name = name->String.trim
      let email = email->String.trim
      let code = code->String.trim
      switch (sent, name, email, code) {
      | (_, "", _, _) | (_, _, "", _) | (true, _, _, "") => ()
      | (false, _, _, _) =>
        redeem(~link, ~name, ~email)
        ->Promise.thenResolve(_ => setSent(_ => true))
        ->Promise.catch(error => {
          failed(error)
          Promise.resolve()
        })
        ->Promise.ignore
      | (true, _, _, _) =>
        page.screen = Opening
        join(~link, ~name, ~email, ~code)
        ->Promise.catch(error => {
          failed(error)
          Promise.resolve()
        })
        ->Promise.ignore
      }
    }
    <main>
      <form className="join" onSubmit=joining>
        <label>
          {React.string("your name")}
          <input id="name" value=name autoFocus=true disabled=sent onChange={typed(setName, ...)} />
        </label>
        <label>
          {React.string("your email")}
          <input id="email" type_="email" value=email disabled=sent onChange={typed(setEmail, ...)} />
        </label>
        {sent
          ? <label>
              {React.string("the code radif dev printed")}
              <input id="code" value=code autoFocus=true onChange={typed(setCode, ...)} />
            </label>
          : React.null}
        <button type_="submit"> {React.string(sent ? "join" : "send a code")} </button>
      </form>
    </main>
  }
}

module Croquis = {
  @react.component
  let make = () => {
    TiliaReact.useTilia()
    <>
      {switch page.screen {
      | Opening =>
        <main>
          <p className="status"> {React.string("opening")} </p>
        </main>
      | Joining(link) => <Join link />
      | Waiting(waiting) => <Wait waiting />
      | Editing(opened) => <Editor opened />
      | Failed(message) =>
        <main>
          <p className="status"> {React.string("the page could not open: " ++ message)} </p>
        </main>
      }}
      {switch page.browse {
      | Some(browse) => <Browse.View browse />
      | None => React.null
      }}
    </>
  }
}

let style = `
  :root { color-scheme: light; --black: #000; --grey: #6b6b6b; --faint: #f1f1f1; --red: #e2231a; }
  body { margin: 0; font-family: Jost, Helvetica, Arial, sans-serif; font-size: 1.15rem; line-height: 1.5; color: var(--black); background: #fff; }
  main { max-width: 46rem; padding: 3rem 2rem; }
  h1 { font-size: 3rem; font-weight: 700; letter-spacing: -0.04em; margin: 0 0 2rem; }
  h1::after { content: ""; display: block; width: 5rem; height: 0.5rem; margin-top: 1rem; background: var(--red); }
  .editor { outline: none; caret-color: var(--red); border-top: 2px solid var(--black); padding-top: 1rem; }
  .editor::after { content: ""; display: block; clear: both; }
  .editor p, .editor li { margin: 0 0 1rem; min-height: 1.5em; }
  .editor code { font-family: "IBM Plex Mono", monospace; font-size: 0.85em; background: var(--faint); padding: 0.05em 0.3em; }
  .atom { display: inline-block; cursor: pointer; border-radius: 2px; }
  .display { text-align: center; }
  .atom--display { display: block; }
  .image { display: block; max-width: 100%; margin: 0 auto; }
  .image__placeholder { display: grid; place-items: center; width: 100%; min-height: 1.5em; margin: 0 auto; background: var(--faint); }
  .image__frame { position: relative; display: block; width: fit-content; max-width: 100%; margin: 0 auto; }
  .image__upload { position: absolute; right: 0.5rem; bottom: 0.5rem; display: flex; flex-direction: column; gap: 0.2rem; padding: 0.2rem 0.5rem; border-radius: 2px; background: rgb(255 255 255 / 0.9); color: var(--black); font-size: 0.75rem; }
  .image__bar { display: block; width: 6rem; height: 3px; background: var(--faint); }
  .image__sent { display: block; height: 100%; background: var(--red); }
  .image__download { display: grid; place-items: center; width: 3rem; height: 3rem; }
  .image__download > * { grid-area: 1 / 1; }
  .image__ring { width: 100%; height: 100%; transform: rotate(-90deg); }
  .image__track, .image__received { fill: none; stroke-width: 2.5; }
  .image__track { stroke: #fff; }
  .image__received { stroke: var(--black); }
  .image__share { color: var(--black); font-size: 0.7rem; }
  .image__missing { color: var(--grey); font-size: 0.85rem; }
  .image--left { float: left; margin: 0.25rem 1.5rem 0.75rem 0; }
  .image--right { float: right; margin: 0.25rem 0 0.75rem 1.5rem; }
  .widget { z-index: 10; background: #fff; border: 1px solid var(--black); box-shadow: 0 4px 16px rgb(0 0 0 / 0.12); padding: 0.3rem; }
  .placement { display: flex; gap: 0.75rem; outline: none; }
  .placement__group { display: flex; gap: 0.15rem; }
  button[aria-pressed="true"] { background: var(--black); color: #fff; }
  .status { color: var(--grey); font-size: 0.85rem; border-top: 1px solid var(--faint); padding-top: 0.5rem; }
  .others { list-style: none; padding: 0; margin: 0.5rem 0; color: var(--grey); font-size: 0.85rem; }
  .others li { display: flex; align-items: center; gap: 0.75rem; margin: 0.25rem 0; }
  .join { display: flex; align-items: flex-end; gap: 0.75rem; }
  .join label { display: flex; flex-direction: column; gap: 0.25rem; color: var(--grey); font-size: 0.85rem; }
  input { font: inherit; font-size: 1.15rem; padding: 0.25rem 0.5rem; border: 1px solid var(--grey); border-radius: 2px; }
  button { font: inherit; font-size: 0.85rem; padding: 0.2rem 0.7rem; border: 1px solid var(--black); border-radius: 2px; background: #fff; color: var(--black); cursor: pointer; }
  button:hover { background: var(--black); color: #fff; }
`

ReactDOM.querySelector("#root")->Option.forEach(root =>
  ReactDOM.Client.createRoot(root)->ReactDOM.Client.Root.render(
    <>
      <style> {React.string(style ++ Browse.style)} </style>
      <Croquis />
    </>,
  )
)

switch (session, link) {
| (Some(token), _) =>
  open_(token)
  ->Promise.catch(error => {
    failed(error)
    Promise.resolve()
  })
  ->Promise.ignore
| (None, Some(link)) => page.screen = Joining(link)
| (None, None) => page.screen = Failed("the address names no session and no link")
}
