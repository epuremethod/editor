// What the view needs from the browser, and nothing more: the selection,
// the nodes under a block, and the input events contentEditable fires.

type node = Dom.element
type selection
type event

@val external document: node = "document"
@send external rootOf: node => node = "getRootNode"
@get external ownSelection: node => Nullable.t<unknown> = "getSelection"
@send external selectionOf: node => Nullable.t<selection> = "getSelection"
@get external activeOf: node => Nullable.t<node> = "activeElement"

// The selection of the tree a root sits in. Inside a shadow root the
// document's selection and focus point at the shadow host, so an editor
// reads its own tree's: Chrome gives a shadow root its own selection, and
// where a tree has none, the document's serves.
let selectionIn = (root: node) => {
  let tree = root->rootOf
  tree->ownSelection->Nullable.isNullable ? document->selectionOf : tree->selectionOf
}

// The focused element of the tree a root sits in.
let activeIn = (root: node) => root->rootOf->activeOf
@val @scope("document") external listen: (string, event => unit) => unit = "addEventListener"
@val @scope("document") external unlisten: (string, event => unit) => unit = "removeEventListener"

@get external anchorNode: selection => Nullable.t<node> = "anchorNode"
@get external anchorOffset: selection => int = "anchorOffset"
@get external focusNode: selection => Nullable.t<node> = "focusNode"
@get external focusOffset: selection => int = "focusOffset"
@send external place: (selection, node, int, node, int) => unit = "setBaseAndExtent"
@get external collapsed: selection => bool = "isCollapsed"

// Whether the anchor of a selection is its earlier end. The range of a
// selection runs forward whichever way it was made.
let anchorFirst: selection => bool = %raw(`selection => {
  if (selection.rangeCount === 0) return true
  const range = selection.getRangeAt(0)
  return selection.anchorNode === range.startContainer && selection.anchorOffset === range.startOffset
}`)

@get external nodeType: node => int = "nodeType"
@get external nodeValue: node => Nullable.t<string> = "nodeValue"
@get external rawText: node => string = "textContent"

// The plain text of a node. contentEditable writes a no-break space where
// a space touches an element's edge, and that is the browser's noise, not
// the text.
let textContent = (node: node) => node->rawText->String.replaceAll("\u00a0", " ")
@get external parent: node => Nullable.t<node> = "parentNode"
@get external children: node => 'list = "childNodes"
@val @scope("Array") external listed: 'list => array<node> = "from"
@send external closest: (node, string) => Nullable.t<node> = "closest"
@send external query: (node, string) => Nullable.t<node> = "querySelector"
@send external queryAll: (node, string) => 'list = "querySelectorAll"
@send external matches: (node, string) => bool = "matches"
@send external attribute: (node, string) => Nullable.t<string> = "getAttribute"
@send external setAttribute: (node, string, string) => unit = "setAttribute"
@send external removeAttribute: (node, string) => unit = "removeAttribute"
@send external contains: (node, node) => bool = "contains"
@send external position: (node, node) => int = "compareDocumentPosition"
@send external on: (node, string, event => unit) => unit = "addEventListener"
@send external off: (node, string, event => unit) => unit = "removeEventListener"
@send external focus: node => unit = "focus"
type focusOptions = {preventScroll: bool}
@send external focusWith: (node, focusOptions) => unit = "focus"
let focusStill = (node: node) => node->focusWith({preventScroll: true})

@get external inputType: event => string = "inputType"
@get external data: event => Nullable.t<string> = "data"
@get external composing: event => bool = "isComposing"
@send external prevent: event => unit = "preventDefault"

type transfer
@get external transfer: event => Nullable.t<transfer> = "dataTransfer"
@send external getData: (transfer, string) => string = "getData"
@send external setData: (transfer, string, string) => unit = "setData"

// The selection under `root` as HTML, as the page draws it.
let selectedHtml: node => string = %raw(`root => {
  const tree = root.getRootNode()
  const selection = (tree.getSelection && tree.getSelection()) || document.getSelection()
  if (!selection || selection.rangeCount === 0) return ""
  const box = document.createElement("div")
  box.appendChild(selection.getRangeAt(0).cloneContents())
  return box.innerHTML
}`)

// A file the clipboard holds, as the browser hands it over.
type file
type fileList
@get external clipboard: event => Nullable.t<transfer> = "clipboardData"
@get external fileList: transfer => fileList = "files"
@val @scope("Array") external fromFiles: fileList => array<file> = "from"
let files = (transfer: transfer) => transfer->fileList->fromFiles

let isText = (node: node) => nodeType(node) == 3

// An atom is an element the browser may not edit, standing for the
// characters of a reference. Its `data-atom` attribute holds them, so the
// atom counts as that text wherever text is counted, whatever it draws.
let atomText = (node: node) => isText(node) ? None : node->attribute("data-atom")->Nullable.toOption

let isAtom = (node: node) => atomText(node)->Option.isSome

// The atom a node sits inside, if any.
let atomAround = (node: node) =>
  (isText(node) ? node->parent->Nullable.toOption : Some(node))->Option.flatMap(element =>
    element->closest("[data-atom]")->Nullable.toOption
  )

// The cell of a table a node sits in, if any.
let cellAround = (node: node) =>
  (isText(node) ? node->parent->Nullable.toOption : Some(node))->Option.flatMap(element =>
    element->closest("td, th")->Nullable.toOption
  )

// The cells of a row of a table, in order.
let cellsOf = (row: node) =>
  row->children->listed->Array.filter(child => !isText(child) && child->matches("td, th"))

// The column of a cell in its row.
let cellIndex = (cell: node) =>
  cell->parent->Nullable.toOption->Option.mapOr(0, row => cellsOf(row)->Array.indexOf(cell))

// The editor a node sits in: the nearest root marked `data-editor`. An
// editor drawn inside an atom is its own.
let editorAround = (node: node) =>
  (isText(node) ? node->parent->Nullable.toOption : Some(node))->Option.flatMap(element =>
    element->closest("[data-editor]")->Nullable.toOption
  )

// The id of the atom a node sits inside, if any, among the atoms of the
// editor at `root`. An atom around that root belongs to an outer editor.
let refAround = (node: node, ~root: node) =>
  atomAround(node)
  ->Option.filter(atom => root->contains(atom))
  ->Option.flatMap(atom => atom->attribute("data-ref")->Nullable.toOption)

// The row of a table level with the pointer, where the page lays rows out.
let rowLevel: (node, ReactEvent.Mouse.t) => Nullable.t<node> = %raw(`(root, event) =>
  [...root.querySelectorAll("tr")].find(row => {
    const box = row.getBoundingClientRect()
    return box.height > 0 && event.clientY >= box.top && event.clientY < box.bottom
  }) ?? null`)

@get external target: event => Nullable.t<node> = "target"
@get external keyTarget: ReactEvent.Keyboard.t => Nullable.t<node> = "target"
@get external mouseTarget: ReactEvent.Mouse.t => Nullable.t<node> = "target"
@get external buttons: event => int = "buttons"

// Whether the main button is down while the pointer moves.
let pressed = (event: event) => Int.bitwiseAnd(event->buttons, 1) != 0

// The element under the pointer. A listener on the document sees an
// element inside a shadow root as its host.
let pointed: event => Nullable.t<node> = %raw(`event => event.composedPath()[0] ?? event.target`)

@get external clientX: event => float = "clientX"
@get external clientY: event => float = "clientY"
@get external key: event => string = "key"


type box = {top: float, bottom: float, height: float, left: float, width: float}
@send external box: node => box = "getBoundingClientRect"

let placeTop: (node, float) => unit = %raw(`(element, top) => { element.style.top = top + "px" }`)
let placeLeft: (node, float) => unit = %raw(`(element, left) => {
  element.style.left = left + "px"
}`)

// An element across a part of its parent, from a left edge, at a width.
let placeSpan: (node, float, float) => unit = %raw(`(element, left, width) => {
  element.style.left = left + "px"
  element.style.right = "auto"
  element.style.width = width + "px"
}`)

// An element back to the sides its style sheet gives it.
let clearSide: node => unit = %raw(`element => {
  element.style.removeProperty("left")
  element.style.removeProperty("right")
  element.style.removeProperty("width")
}`)

@get external width: node => float = "offsetWidth"

// A drag's ghost at a point of the screen, at a width.
let placeAt: (node, float, float, float) => unit = %raw(`(element, left, top, width) => {
  element.style.left = left + "px"
  element.style.top = top + "px"
  element.style.width = width + "px"
}`)

// Copies of the elements a drag carries, with no ids, so the page keeps one
// element for each id. A row stays in a table and an item in a list, so the
// copy keeps its look.
let copyInto: (node, array<node>) => unit = %raw(`(ghost, sources) => {
  ghost.replaceChildren()
  for (const source of sources) {
    const copy = source.cloneNode(true)
    copy.removeAttribute("id")
    for (const inner of copy.querySelectorAll("[id]")) inner.removeAttribute("id")
    copy.removeAttribute("contenteditable")
    copy.removeAttribute("data-carried")
    const tag = copy.tagName
    let wrapped = copy
    if (tag === "TR") {
      const table = document.createElement("table")
      table.className = source.closest("table")?.className ?? ""
      table.style.width = source.getBoundingClientRect().width + "px"
      table.style.tableLayout = "fixed"
      Array.from(source.children).forEach((cell, index) => {
        const copied = copy.children[index]
        if (copied) copied.style.width = cell.getBoundingClientRect().width + "px"
      })
      ghost.classList.add("editor__ghost--row")
      const body = document.createElement("tbody")
      body.append(copy)
      table.append(body)
      wrapped = table
    } else if (tag === "LI") {
      const list = document.createElement(source.parentElement?.tagName === "OL" ? "ol" : "ul")
      list.append(copy)
      wrapped = list
    }
    ghost.append(wrapped)
  }
}`)

// The cursor of the whole page, while a drag runs.
let pageCursor: string => unit = %raw(`cursor => { document.documentElement.style.cursor = cursor }`)

// The DOM position where a caret would land under the pointer. Firefox and
// Chrome answer `caretPositionFromPoint`, and look inside a shadow root
// only when told to. Older Safari answers `caretRangeFromPoint` alone, and
// jsdom answers neither.
let caretUnder: (node, event) => Nullable.t<(node, int)> = %raw(`(root, event) => {
  const tree = root.getRootNode()
  const shadowRoots = tree instanceof ShadowRoot ? [tree] : []
  if (document.caretPositionFromPoint) {
    const at = document.caretPositionFromPoint(event.clientX, event.clientY, { shadowRoots })
    return at ? [at.offsetNode, at.offset] : null
  }
  if (document.caretRangeFromPoint) {
    const at = document.caretRangeFromPoint(event.clientX, event.clientY)
    return at ? [at.startContainer, at.startOffset] : null
  }
  return null
}`)

// Whether the browser runs on macOS, where the command key is ⌘ and not
// Ctrl. Chrome names the system "macOS" in `userAgentData` and "MacIntel"
// in `platform`.
let isMac: unit => bool = %raw(`() => {
  const nav = globalThis.navigator
  return /mac|iphone|ipad/i.test(nav?.userAgentData?.platform ?? nav?.platform ?? "")
}`)

// Follows a link with no host to follow it: an address on the page's own
// site opens in the same tab, and any other in a new tab. Both go through
// `window.open`: jsdom implements no `location.assign`.
let follow: string => unit = %raw(`href => {
  let same = false
  try { same = new URL(href, location.href).origin === location.origin } catch {}
  if (same) window.open(href, "_self")
  else window.open(href, "_blank", "noopener")
}`)

// Every unit of text under a node, in document order: a text node or an
// atom, never the nodes an atom draws.
let rec units = (node: node): array<node> =>
  isText(node) || isAtom(node) ? [node] : node->children->listed->Array.flatMap(units)

// Chrome holds no caret beside an atom at the edge of a block unless a text
// node stands there, so a zero-width space is written on each side of an
// atom. It is the browser's scaffolding, not text: it counts as nothing.
let zwsp = "\u200b"

let raw = (node: node) => node->nodeValue->Nullable.toOption->Option.getOr("")

let unitText = (node: node) =>
  switch atomText(node) {
  | Some(text) => text
  | None => raw(node)->String.replaceAll(zwsp, "")
  }

let length = (node: node) => unitText(node)->String.length

// The plain text under a node: contentEditable writes a no-break space where
// a space touches an element's edge, and that is the browser's noise, not
// the text. An atom counts as its reference.
let plainText = (node: node) =>
  units(node)->Array.map(unitText)->Array.join("")->String.replaceAll("\u00a0", " ")

// The text of every unit before `unit` in document order.
let before = (all: array<node>, unit: node) =>
  all
  ->Array.filter(other => Int.bitwiseAnd(unit->position(other), 2) != 0)
  ->Array.reduce(0, (sum, other) => sum + length(other))

// The mark at the start of a cell of a table counts as the newline that
// parts it from the cell before.
let isCellEdge = (node: node) => !isText(node) && !(node->attribute("data-cell")->Nullable.isNullable)

// Whether the caret stands on the first line of its cell, or of its block
// outside a table, or on its last. A cell or a block that wraps keeps Up and
// Down for the browser inside it. With `atFocus` the line is the focus's,
// not the start's. jsdom measures no line.
let onEdgeLine: (selection, bool, bool) => bool = %raw(`(selection, up, atFocus) => {
  if (selection.rangeCount === 0) return true
  let range = selection.getRangeAt(0)
  if (atFocus) {
    range = document.createRange()
    range.setStart(selection.focusNode, selection.focusOffset)
  }
  const rect = range.getClientRects?.()[0]
  const node = range.startContainer
  const cell = (node.nodeType === 3 ? node.parentNode : node).closest('td, th, [id^="block-"]')
  if (!rect || !cell) return true
  const box = cell.getBoundingClientRect()
  return up ? rect.top - box.top < rect.height : box.bottom - rect.bottom < rect.height
}`)

// The plain-text offset inside `root` of a DOM position. A position inside
// an atom is its end, since the caret never sits inside one.
let offsetOf = (root: node, node: node, offset: int) => {
  let all = units(root)
  switch atomAround(node) {
  | Some(atom) => before(all, atom) + length(atom)
  | None =>
    if isText(node) {
      before(all, node) +
      raw(node)->String.slice(~start=0, ~end=offset)->String.replaceAll(zwsp, "")->String.length
    } else {
      let kids = node->children->listed
      switch kids->Array.get(offset) {
      // A position before the mark that opens a cell is the start of the cell.
      | Some(child) if isCellEdge(child) => before(all, child) + length(child)
      | Some(child) => before(all, child)
      | None =>
        all
        ->Array.filter(unit => node->contains(unit))
        ->Array.reduce(0, (sum, unit) => sum + length(unit)) +
          all
          ->Array.filter(unit =>
            !(node->contains(unit)) && Int.bitwiseAnd(node->position(unit), 2) != 0
          )
          ->Array.reduce(0, (sum, unit) => sum + length(unit))
      }
    }
  }
}

@get external previous: node => Nullable.t<node> = "previousSibling"
@get external next: node => Nullable.t<node> = "nextSibling"

// The position beside an atom: in the text node that stands there, and in
// its parent when none does.
let beside = (atom: node, ~after) =>
  switch (after ? atom->next : atom->previous)->Nullable.toOption {
  | Some(text) if isText(text) => (text, after ? 0 : raw(text)->String.length)
  | _ =>
    let parent = atom->parent->Nullable.getUnsafe
    let index = parent->children->listed->Array.indexOf(atom)
    (parent, after ? index + 1 : index)
  }

// The raw index in a text node after `count` characters that count.
let rawIndex = (node: node, count: int) => {
  let text = raw(node)
  let rec seek = (index, seen) =>
    seen == count || index >= text->String.length
      ? index
      : seek(index + 1, text->String.charAt(index) == zwsp ? seen : seen + 1)
  seek(0, 0)
}

// The DOM position of a plain-text offset inside `root`. An offset at the
// edge of an atom is the position beside it.
let pointAt = (root: node, offset: int): (node, int) => {
  let all = units(root)
  let rec seek = (index, at) =>
    switch all->Array.get(index) {
    | Some(unit) =>
      let size = length(unit)
      if isAtom(unit) {
        // An atom that counts as nothing, such as a task's box, has the
        // caret after it.
        if size == 0 && offset >= at {
          seek(index + 1, at)
        } else if offset <= at {
          beside(unit, ~after=false)
        } else if offset <= at + size {
          beside(unit, ~after=true)
        } else {
          seek(index + 1, at + size)
        }
      } else if at + size >= offset {
        (unit, rawIndex(unit, offset - at))
      } else {
        seek(index + 1, at + size)
      }
    | None =>
      switch all->Array.get(all->Array.length - 1) {
      | Some(last) => isAtom(last) ? beside(last, ~after=true) : (last, length(last))
      | None => (root, 0)
      }
    }
  seek(0, 0)
}
