open RadifDb.App
open RadifDb.Data
open Radif.Query

// The radif side of an image: `paste` makes a row of `Image` from a pasted
// file, and `image` brings the image of a row from the row and its
// bytes. A pasted image stands under the document: the section
// that shows it stands, and a standing row references no draft (radif's
// D27). Its required description is a generated name. It carries no
// `Attached`: the use names it. The save of the section that shows the
// row takes it and writes it with the section: radif refuses a section
// whose uses name a row it does not hold. The blob of each image this
// device pasted stays on screen as its source, from the paste until no
// atom holds the row, so it never blinks. The image follows what radif
// says of the bytes: an upload draws the file with its progress, and a
// download draws a placeholder with its own. Each row has one image,
// whichever atoms show it.

type t = {
  paste: TiliaEditor.View.paste,
  /** The image of a row, read from tilia. */
  image: Radif.id => TiliaEditor.Image.t,
  /** Keeps the image of a row until the release it answers runs. */
  hold: Radif.id => unit => unit,
  /** An object URL of each blob this device pasted, by row id. */
  pasted: dict<string>,
  /** The rows of the pastes among `ids` that no save has taken, once
      their size and bytes are known, or `None` when no paste among `ids`
      waits. A row taken is the taker's to write. */
  take: array<Radif.id> => option<promise<array<Radif.record>>>,
}

@val @scope("URL") external createObjectURL: 'blob => string = "createObjectURL"
@val @scope("URL") external revokeObjectURL: string => unit = "revokeObjectURL"
@get external media: TiliaEditor.Browser.file => string = "type"
@get external name: TiliaEditor.Browser.file => string = "name"

let outcome = (run: Reply.outcome<'a> => unit): promise<'a> =>
  Promise.make((resolve, reject) =>
    run({ok: resolve, error: refusal => reject(JsError.make(Radif.Refusal.text(refusal.reason)))})
  )

// Radif's words for an upload, as the image model says them.
let reasonOf = (reason: Transfer.Upload.reason) =>
  switch reason {
  | PartRefused => "a part was refused"
  | CommitRefused => "the upload was not completed"
  | UploadLost => "the upload was lost"
  | RowRefused(refusal) | Transport(refusal) => Radif.Refusal.text(refusal.reason)
  }

let uploadOf = (state: Transfer.Upload.t): TiliaEditor.Image.upload =>
  switch state {
  | Waiting | Done => Waiting
  | Offline => Offline
  | Sending => Sending
  | Committing => Saving
  | Retrying(reason) => Retrying(reasonOf(reason))
  | Stopped(reason) => Stopped(reasonOf(reason))
  }

// What a required `Bytes` field holds before the blob is kept.
let blank: Radif.bytes = {object: "", key: "", digest: "", size: 0.0, media: ""}

let generated = /^paste(\d+)$/

// The number of a generated name, `paste07` is 7, or 0 for any other.
let numberOf = (description: string) =>
  switch generated->RegExp.exec(description) {
  | Some(found) =>
    found
    ->RegExp.Result.matches
    ->Array.get(0)
    ->Option.flatMap(x => x)
    ->Option.flatMap(digits => Int.fromString(digits))
    ->Option.getOr(0)
  | None => 0
  }

let make = (
  ~client: Client.t,
  ~binding: RadifTilia.t,
  ~document: Radif.id,
  ~measure: TiliaEditor.Browser.file => promise<(int, int)>,
): t => {
  let pasted: dict<string> = Dict.make()
  // The row of each paste that no save has taken, by id.
  let waiting: dict<promise<option<Radif.record>>> = Dict.make()
  // The names this binding gave, so that a second paste before the first
  // row is read back takes the next number.
  let names: array<string> = []

  // `paste01` for the first image the document holds, then one past the
  // highest generated name among its images and the names given here.
  let nextName = () => {
    let held = switch binding.load(Radif.under(RadifStore.Image.klass)(document)) {
    | Loaded({data}) => data->Array.map(image => image.described.description)
    | _ => []
    }
    let next =
      held
      ->Array.concat(names)
      ->Array.reduce(0, (top, description) => Math.Int.max(top, numberOf(description))) + 1
    let named = "paste" ++ next->Int.toString->String.padStart(2, "0")
    names->Array.push(named)
    named
  }

  // Each run of a row's load, by row id: a check that a later run
  // overtook sets nothing.
  let runs: dict<int> = Dict.make()
  // The transfer each row follows, and the object URL made of a blob radif
  // answered, by row id.
  let follows: dict<Radif.cancel> = Dict.make()
  let made: dict<string> = Dict.make()
  let unfollow = (id: string) =>
    follows
    ->Dict.get(id)
    ->Option.forEach(cancel => {
      cancel()
      follows->Dict.delete(id)
    })
  let release = (id: string) =>
    made
    ->Dict.get(id)
    ->Option.forEach(url => {
      revokeObjectURL(url)
      made->Dict.delete(id)
    })

  // The row is made first, so its id answers the paste at once. The size
  // and the bytes come after.
  let paste = (file: TiliaEditor.Browser.file) =>
    if !(file->media->String.startsWith("image/")) {
      None
    } else {
      let row = RadifStore.Image.make(
        client.context,
        ~under=document,
        ~document={extension: file->media->String.slice(~start=6)},
        ~file={bytes: blank},
        ~described={description: nextName()},
        ~sized={width: 0.0, height: 0.0},
        ~titled={title: file->name},
      )
      let id = row.entity.id
      pasted->Dict.set(id, createObjectURL(file))
      let kept = async () => {
        let (width, height) = await measure(file)
        let bytes = await outcome(reply => client.bytes(~row=id, Obj.magic(file), reply))
        row.file = {bytes: bytes}
        row.sized = {width: Int.toFloat(width), height: Int.toFloat(height)}
        Some(RadifStore.Image.record(row))
      }
      waiting->Dict.set(
        id,
        kept()->Promise.catch(error => {
          Console.error2("the pasted image was not kept", error)
          Promise.resolve(None)
        }),
      )
      Some({TiliaEditor.View.format: "image", value: String(""), uses: [("src", id)]})
    }

  let load = (id: Radif.id, previous: TiliaEditor.Image.t, set) => {
    let blob = pasted->Dict.get(id)
    let run = runs->Dict.get(id)->Option.getOr(0) + 1
    runs->Dict.set(id, run)
    let current = () => runs->Dict.get(id) == Some(run)
    unfollow(id)
    let uploading = meta =>
      blob->Option.forEach(src =>
        set(TiliaEditor.Image.Uploading({record: id, meta, src, progress: None}))
      )
    // A no match claims fresh only while the client is in step, and then
    // the row is absent. Out of step it claims partial: the row may still
    // be on its way.
    let found = id == "" ? None : Some(binding.load(RadifStore.Image.one->withDrafts->at(id)))
    let row = switch found {
    | None => Ok(None)
    | Some(Loaded({data})) => Ok(Some(data))
    | Some(NoData({reason: NoMatch({claim: Fresh})})) => Ok(None)
    | Some(_) => Error()
    }
    switch row {
    // A pasted row is written once its size and bytes are known: until
    // then the blob stands for it.
    | Error() | Ok(None) if blob != None => uploading(None)
    | Error() => set(Loading(id))
    | Ok(None) => set(Missing(id))
    | Ok(Some(row)) =>
      let meta: TiliaEditor.Image.meta = {
        record: id,
        object: row.file.bytes.object,
        width: row.sized.width->Float.toInt,
        height: row.sized.height->Float.toInt,
        title: row.titled.title,
        description: row.described.description,
      }
      switch previous {
      | Ready({meta: was, src}) if was.object == meta.object =>
        if was != meta {
          set(Ready({meta, src}))
        }
      | _ if meta.object == "" =>
        blob == None ? set(Downloading({meta, progress: None})) : uploading(Some(meta))
      | _ =>
        let source = ref(blob)
        let heardOf: ref<option<Transfer.t>> = ref(None)
        let show = () =>
          if current() {
            switch (heardOf.contents, source.contents) {
            | (Some({state: Upload(Done)}), Some(src)) => set(Ready({meta, src}))
            | (Some({done, total, state: Upload(state)}), Some(src)) =>
              set(
                Uploading({
                  record: id,
                  meta: Some(meta),
                  src,
                  progress: Some({done, total, state: uploadOf(state)}),
                }),
              )
            | (Some({state: Upload(_)}), None) => ()
            | (Some({state: Download(Stopped(_))}), _) => set(Missing(id))
            | (Some({done, total, state: Download(Offline)}), None) =>
              set(Downloading({meta, progress: Some({done, total, state: Offline})}))
            | (Some({done, total, state: Download(Receiving)}), None) =>
              set(Downloading({meta, progress: Some({done, total, state: Receiving})}))
            | (Some({done, total, state: Download(Checking)}), None) =>
              set(Downloading({meta, progress: Some({done, total, state: Checking})}))
            | (None, Some(_)) if blob != None => uploading(Some(meta))
            | (None, Some(_)) => ()
            | (_, Some(src)) => set(Ready({meta, src}))
            | (_, None) => set(Downloading({meta, progress: None}))
            }
          }
        show()
        follows->Dict.set(
          id,
          client.transfers(
            row.file.bytes,
            {
              changed: transfer => {
                heardOf := Some(transfer)
                show()
              },
              error: _ => (),
            },
          ),
        )
        if blob == None {
          client.blob(
            row.file.bytes,
            {
              found: read =>
                if current() {
                  let url = createObjectURL(read)
                  release(id)
                  made->Dict.set(id, url)
                  source := Some(url)
                  show()
                },
              missing: () =>
                if current() {
                  set(Missing(id))
                },
              error: _ =>
                if current() {
                  set(Missing(id))
                },
            },
          )
        }
      }
    }
  }

  // One tilia source for each row, made on its first read.
  let images: dict<{"image": TiliaEditor.Image.t}> = Dict.make()
  let image = (id: Radif.id) =>
    switch images->Dict.get(id) {
    | Some(held) => held["image"]
    | None =>
      let held = Tilia.tilia({
        "image": Tilia.source(TiliaEditor.Image.Loading(id), (previous, set) =>
          load(id, previous, set)
        ),
      })
      images->Dict.set(id, held)
      held["image"]
    }

  // A row no atom holds lets its image go. It waits one tick, so that an
  // atom drawn again holds the row before it goes.
  let holders: dict<int> = Dict.make()
  let drop = (id: Radif.id) => {
    runs->Dict.set(id, runs->Dict.get(id)->Option.getOr(0) + 1)
    unfollow(id)
    release(id)
    images->Dict.delete(id)
    pasted
    ->Dict.get(id)
    ->Option.forEach(url => {
      revokeObjectURL(url)
      pasted->Dict.delete(id)
    })
  }
  let hold = (id: Radif.id) => {
    holders->Dict.set(id, holders->Dict.get(id)->Option.getOr(0) + 1)
    let released = ref(false)
    () =>
      if !released.contents {
        released := true
        holders->Dict.set(id, holders->Dict.get(id)->Option.getOr(1) - 1)
        let _ = setTimeout(() =>
          if holders->Dict.get(id) == Some(0) {
            holders->Dict.delete(id)
            drop(id)
          }
        , 0)
      }
  }

  let take = ids => {
    let taken = ids->Array.filterMap(id => {
      let row = waiting->Dict.get(id)
      waiting->Dict.delete(id)
      row
    })
    taken->Array.length == 0
      ? None
      : Some(Promise.all(taken)->Promise.thenResolve(rows => rows->Array.filterMap(row => row)))
  }

  {paste, image, hold, pasted, take}
}
