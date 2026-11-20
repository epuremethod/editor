// The `operations` transform: a YAML fixture of `@epure/vitest`, rendered as
// one card per scenario. Each card draws the document before the act and the
// document after it, read with the model's own notation reader, so the page
// shows exactly what the test reads. The transform takes the fixture's name
// and reads the file itself: a fixture is a contract, and the double braces
// of a reference in it are not minidoc's variables.

import {readFileSync} from "node:fs"
import katex from "katex"
import * as Blocks from "@minidoc/blocks"
import {parse} from "yaml"
import {read} from "@epure/editor/src/domain/feature/Notation.mjs"
import * as Storage from "@epure/editor/src/domain/feature/Storage.mjs"
import {selectedCells} from "@epure/editor/src/domain/feature/Edit.mjs"
import {slugify} from "./markdown.mjs"

function escape(value) {
  return String(value)
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;")
}

// The part of the selection that lands in one block: a caret offset with
// its pending marks, or the range the block holds of it.
function within(doc, block) {
  const selection = doc.selection
  if (!selection) return {}
  const index = id => doc.blocks.findIndex(candidate => candidate.id === id)
  const [start, stop] = [selection.anchor, selection.focus].sort(
    (a, b) => index(a.block) - index(b.block) || a.offset - b.offset,
  )
  if (start.block === stop.block && start.offset === stop.offset) {
    return start.block === block.id ? {caret: start.offset, pending: selection.pending} : {}
  }
  const here = index(block.id)
  const from = index(start.block)
  const to = index(stop.block)
  if (here < from || here > to) return {}
  const length = block.content.text.length
  return {
    range: [here === from ? start.offset : 0, here === to ? stop.offset : length],
  }
}

// A mark's kind, as the model compiles it: a string, or a link with its
// href, or a reference with its id.
const rank = {Link: 0, Bold: 1, Italic: 2, Code: 3, Ref: 4}
const name = kind => (typeof kind === "string" ? kind : kind.TAG)
const initial = {Bold: "B", Italic: "I", Code: "`", Link: "K"}

// An atom's value as text: a string as it is, any other value as JSON.
const shownValue = value => (typeof value === "string" ? value : JSON.stringify(value))

// The uses of one atom, each its slot and its row.
const usesOf = (uses, id) =>
  Object.entries(uses ?? {})
    .filter(([key]) => key.startsWith(`${id}.`))
    .map(([key, row]) => [key.slice(id.length + 1), row])

// An atom, drawn the way the editor draws it: a formula through KaTeX,
// inline or in display mode by its block's form, an image as a frame around
// the row its use `src` names, a drawing of minidoc's blocks, such as
// `states`, as minidoc draws it, any other format as its value, and a
// reference to no atom as itself. The card shows what the person sees,
// never the source in the line.
const drawings = new Set(Blocks.keys({}))

function atom(id, atoms, uses, display) {
  const atom = atoms[id]
  if (atom?.literal) {
    return `<span class="op__opaque"><span class="tree__type">${escape(atom.format)}</span><span class="tree__source">${escape(shownValue(atom.value))}</span></span>`
  }
  const value = atom === undefined ? "" : shownValue(atom.value).replace("|", "")
  const src = usesOf(uses, id).find(([slot]) => slot === "src")
  const inner =
    atom === undefined
      ? `<span class="tree__missing">${escape(`{{${id}}}`)}</span>`
      : atom.format === "latex"
        ? katex.renderToString(value, {displayMode: display, throwOnError: false})
        : atom.format === "image"
          ? `<span class="tree__source"><span aria-hidden="true">▣ </span>${escape(src ? src[1] : value)}</span>`
          : drawings.has(atom.format)
            ? `<span class="tree__drawing">${Blocks.render(Blocks.read(`::: ${atom.format}\n${value}\n:::\n`, {}), {})}</span>`
            : `<span class="tree__source">${escape(value)}</span>`
  return `<span class="tree__atom${display ? " tree__atom--display" : ""}">${inner}</span>`
}

function wrap(mark, inner, {atoms, uses, display}) {
  switch (name(mark.kind)) {
    case "Bold":
      return `<strong>${inner}</strong>`
    case "Italic":
      return `<em>${inner}</em>`
    case "Code":
      return `<code>${inner}</code>`
    case "Ref":
      return atom(mark.kind._0, atoms, uses, display)
    default:
      return `<a href="${escape(mark.kind._0)}">${inner}</a>`
  }
}

const covering = (marks, at) => marks.filter(mark => mark.start <= at && at < mark.stop)
const sameSet = (a, b) => a.length === b.length && a.every(kind => b.some(other => name(other) === name(kind)))

// The caret, with the marks it holds when they are worth showing: at a mark
// boundary, or when they differ from the character before it. An atom is
// never entered, so its edges are not a boundary and it holds no mark.
const enterable = marks => marks.filter(mark => name(mark.kind) !== "Ref")
function caretHtml(content, at, pending) {
  const marks = enterable(content.marks)
  const before = at > 0 ? covering(marks, at - 1).map(mark => mark.kind) : []
  const boundary = marks.some(mark => mark.start === at || mark.stop === at)
  const shown = boundary || !sameSet(pending, before)
  const label = pending.length ? pending.map(kind => initial[name(kind)]).join("") : "–"
  return `<span class="tree__caret"></span>${shown ? `<span class="tree__pending">${label}</span>` : ""}`
}

function text(doc, block, atoms = {}, uses = {}) {
  return painted(block.content, within(doc, block), {atoms, uses, display: block.form === "Display"})
}

function painted(content, {caret, pending, range}, context) {
  const cuts = new Set([0, content.text.length])
  content.marks.forEach(mark => cuts.add(mark.start).add(mark.stop))
  if (caret !== undefined) cuts.add(caret)
  if (range) cuts.add(range[0]).add(range[1])
  const offsets = [...cuts].sort((a, b) => a - b)
  let html = ""
  offsets.forEach((at, index) => {
    if (range && at === range[1]) html += "</mark>"
    if (caret === at) html += caretHtml(content, at, pending)
    if (range && at === range[0]) html += '<mark class="tree__range">'
    const next = offsets[index + 1]
    if (next === undefined) return
    const marks = covering(content.marks, at).sort((a, b) => rank[name(b.kind)] - rank[name(a.kind)])
    html += marks.reduce((inner, mark) => wrap(mark, inner, context), escape(content.text.slice(at, next)))
  })
  return html
}

// A block's form, drawn as the prefix the notation writes for it.
function lead(block) {
  const form = block.form
  if (form === "Item") return '<span class="tree__form">- </span>'
  if (form === "Display") return '<span class="tree__form">:: </span>'
  if (form?.TAG === "Heading") return `<span class="tree__form">${"#".repeat(form._0)} </span>`
  if (form?.TAG === "Numbered") return `<span class="tree__form">${form._0.number}. </span>`
  return ""
}

const isStart = block => block.form?.TAG === "Callout"

// A task, drawn as a box, open or ticked, then its text. The box is the
// task's form, not text, as a heading's hashes are.
function taskBox(block) {
  const form = block.form
  const done = form?.TAG === "Task" ? form._0 : form?.TAG === "Numbered" ? form._0.box : undefined
  if (done === undefined) return ""
  return `<span class="tree__box${done ? " tree__box--done" : ""}" role="img" aria-label="${done ? "done task" : "open task"}"></span>`
}

// One field of a callout's start or a code block, the text from `from` to
// `to`, with the caret or the part of a range it holds. An empty field
// shows its name, faint.
function field(doc, block, from, to, name, kind = "tree__field") {
  const whole = block.content.text
  const {caret, range} = within(doc, block)
  const value = whole.slice(from, to)
  const [lo, hi] = range ? [Math.max(range[0], from), Math.min(range[1], to)] : [to, to]
  const marked = lo < hi
  const at = offset => (caret === offset ? '<span class="tree__caret"></span>' : "")
  const piece = (a, b) => escape(whole.slice(a, b))
  const html = marked
    ? `${piece(from, lo)}<mark class="tree__range">${piece(lo, hi)}</mark>${piece(hi, to)}`
    : caret !== undefined && caret >= from && caret <= to
      ? `${piece(from, caret)}${at(caret)}${piece(caret, to)}`
      : piece(from, to)
  const empty = value === "" && name ? ` ${kind}--empty" data-name="${name}` : ""
  return `<span class="${kind}${empty}">${html}</span>`
}

// A callout's start: its kind, then its author and its date as two fields.
function start(doc, block) {
  const whole = block.content.text
  const parting = whole.indexOf("\n")
  return `<span class="tree__kind">${escape(block.form._0.kind)}</span>${field(doc, block, 0, parting, "author")}${field(doc, block, parting + 1, whole.length, "date")}`
}

const isCode = block => block.form?.TAG === "Code"

const isRow = block => block.form === "Row" || block.form?.TAG === "Table"

const alignName = align => (typeof align === "string" ? align.toLowerCase() : "natural")

// A row of a table: one box for each cell, the caret and the range cut to
// the cell they fall in. Selected cells draw as selected boxes, with no
// caret and no range.
function cells(doc, block, atoms, uses) {
  const whole = block.content.text
  const chosen = selectedCells(doc)
  const held = chosen ? {} : within(doc, block)
  const row = doc.blocks.indexOf(block)
  const picked = index =>
    chosen !== undefined &&
    row >= chosen.top &&
    row <= chosen.bottom &&
    index >= chosen.left &&
    index <= chosen.right
  const aligns = block.form?.TAG === "Table" ? block.form._0.aligns : []
  let start = 0
  const parts = whole.split("\n").map((part, index) => {
    const stop = start + part.length
    const marks = block.content.marks
      .filter(mark => mark.start >= start && mark.stop <= stop)
      .map(mark => ({...mark, start: mark.start - start, stop: mark.stop - start}))
    const here = {}
    if (held.caret !== undefined && held.caret >= start && held.caret <= stop) {
      here.caret = held.caret - start
      here.pending = held.pending
    }
    if (held.range) {
      const lo = Math.max(held.range[0], start)
      const hi = Math.min(held.range[1], stop)
      if (lo < hi) here.range = [lo - start, hi - start]
    }
    const inner = painted({text: part, marks}, here, {atoms, uses, display: false})
    const align = aligns[index] === undefined ? "" : ` tree__cell--${alignName(aligns[index])}`
    const selected = picked(index) ? " tree__cell--selected" : ""
    start = stop + 1
    return `<span class="tree__cell${align}${selected}">${inner || "&#8203;"}</span>`
  })
  const kind = block.form === "Row" ? "" : " tree__cells--header"
  return `<span class="tree__cells${kind}" style="--columns:${parts.length}">${parts.join("")}</span>`
}

// A code block: its language as a field, then its lines in a frame. An
// empty last line draws with a zero-width space, so the caret has a line.
function codeRow(doc, block) {
  const whole = block.content.text
  const parting = whole.indexOf("\n")
  const lines = field(doc, block, parting + 1, whole.length, "", "tree__code")
  const last = whole === "" || whole.endsWith("\n") ? "&#8203;" : ""
  return `${field(doc, block, 0, parting, "language")}${lines.replace(/<\/span>$/, `${last}</span>`)}`
}

// The frame a block draws in: the top of a callout on its start, the sides
// on each block in it, and the bottom on its last.
function frame(doc, index) {
  const block = doc.blocks[index]
  const next = doc.blocks[index + 1]
  const closes = next === undefined || !next.inCallout
  if (isStart(block)) return ` tree__frame tree__frame--start${closes ? " tree__frame--last" : ""}`
  if (block.inCallout) return ` tree__frame tree__frame--in${closes ? " tree__frame--last" : ""}`
  return ""
}

// The atoms under a document: id, format, value, param and uses. A pipe in
// a value is the box's caret, drawn as the caret is drawn in a block. A
// param is written as `place` takes it, and a use as its slot and row.
function sourceHtml(text) {
  const at = text.indexOf("|")
  if (at === -1) return escape(text)
  return `${escape(text.slice(0, at))}<span class="tree__caret"></span>${escape(text.slice(at + 1))}`
}

function paramHtml(param) {
  const pairs = Object.entries(param ?? {}).map(([key, value]) => `${key}=${value}`)
  return pairs.length ? ` <span class="tree__param">${escape(pairs.join(", "))}</span>` : ""
}

function usesHtml(uses, id) {
  const pairs = usesOf(uses, id).map(([slot, row]) => `${slot} → ${row}`)
  return pairs.length ? ` <span class="tree__use">${escape(pairs.join(", "))}</span>` : ""
}

function listed(atoms, uses) {
  const shown = Object.entries(atoms ?? {}).filter(([, atom]) => !atom.literal)
  const rows = shown.map(([id, atom]) => {
    const value = shownValue(atom.value)
    return `<div class="tree__atom${typeof atom.value === "string" && value.includes("|") ? " tree__atom--open" : ""}"><span class="tree__id">${escape(id)}</span><span class="tree__type">${escape(atom.format)}</span><span class="tree__source">${sourceHtml(value)}${paramHtml(atom.param)}${usesHtml(uses, id)}</span></div>`
  })
  return rows.length ? `<div class="tree__atoms">${rows.join("")}</div>` : ""
}

// A display the selection holds whole draws as a selected block, as the
// editor draws it, with no range over its text.
function held(doc, block) {
  if (block.form !== "Display") return false
  const {range} = within(doc, block)
  return range !== undefined && range[0] === 0 && range[1] === block.content.text.length
}

function tree(doc, atoms, uses) {
  const blocks = doc.blocks
    .map((block, index) => {
      const heading = block.form?.TAG === "Heading" ? " tree__text--heading" : ""
      const code = isCode(block) ? " tree__text--code" : ""
      const shown = isStart(block)
        ? start(doc, block)
        : isCode(block)
          ? codeRow(doc, block)
          : isRow(block)
            ? cells(doc, block, atoms, uses)
            : held(doc, block)
              ? `${lead(block)}${text({...doc, selection: undefined}, block, atoms, uses)}`
              : `${lead(block)}${taskBox(block)}${text(doc, block, atoms, uses) || '<span class="tree__empty">—</span>'}`
      const whole = held(doc, block) ? " tree__text--held" : ""
      return `<li class="tree__block"><span class="tree__id">${escape(block.id)}</span><span class="tree__text${heading}${code}${whole}${frame(doc, index)}">${shown}</span></li>`
    })
    .join("")
  return `<ol class="tree">${blocks}</ol>${listed(atoms, uses)}`
}

// The argument of `input`, plain text with its caret, drawn the way a block
// draws it.
function line(source) {
  const {doc} = read(source, true)
  return doc.blocks.map(block => text(doc, block)).join("")
}

// The argument of `paste`, a document in the notation, drawn one block a
// line, its references drawn from the atoms the section holds.
function lines(source, atoms, uses) {
  const {doc} = read(source)
  return doc.blocks.map(block => text(doc, block, atoms, uses)).join("\n")
}

const actLine = /^(\w+|->|<-)(?:\((.*)\))?$/s

function parsed(when) {
  return (Array.isArray(when) ? when : [when]).map(said => {
    const found = actLine.exec(said.trim())
    if (!found) throw new Error(`An act reads as a word with an argument: ${said}`)
    return {name: found[1], argument: found[2]}
  })
}

// One keycap per act: the key that runs it.
const keys = {
  backspace: "⌫",
  delete: "⌦",
  enter: "↵",
  input: "a",
  "->": "→",
  "<-": "←",
  bold: "B",
  italic: "I",
  code: "`",
  link: "K",
  moveUp: "⇧↑",
  moveDown: "⇧↓",
  paste: "⌘V",
  click: "⌖",
  cells: "⌥↘",
  heading: "H",
  paragraph: "P",
  item: "•",
  numbered: "⇧⌘7",
  display: "⌥4",
  insert: "⌘M",
  edit: "⌖",
  escape: "⎋",
  tab: "⇥",
  shiftTab: "⇧⇥",
  cmdEnter: "⌘↵",
  kind: "▾",
  resolve: "×",
  embed: "⌘V",
  place: "⤢",
  use: "⇄",
  up: "↑",
  down: "↓",
  rowBelow: "⌃⌥↓",
  rowAbove: "⌃⌥↑",
  columnRight: "⌃⌥→",
  columnLeft: "⌃⌥←",
  deleteRow: "⌃⌥⌫",
  deleteColumn: "⌃⌥⇧⌫",
  undo: "⌘Z",
  redo: "⇧⌘Z",
  copy: "⌘C",
  cut: "⌘X",
  pasteText: "⌘V",
}

function sign(name) {
  return `<span class="op__key" aria-hidden="true">${keys[name] ?? "→"}</span>`
}

// The keycaps sit between the two panels. The acts themselves, name and
// argument, take a row under the panels, since an argument of `input` is a
// whole block in the notation and is drawn with its caret.
function acts(when) {
  return parsed(when)
    .map(({name}) => sign(name))
    .join("")
}

// The shortcuts a scenario names, in the order the editor tries them,
// drawn as a row of their own before the acts.
function shortcuts(names) {
  if (!names) return ""
  const shown = `<span class="op__argument-text">${names.map(escape).join(", ")}</span>`
  return `<div class="op__argument"><kbd class="op__act-name">shortcuts</kbd>${shown}</div>`
}

function arguments_(when, atoms, uses, names) {
  const rows = parsed(when).map(({name, argument}) => {
    const shown =
      argument === undefined
        ? ""
        : name === "pasteText"
          ? fileLines(argument)
          : `<span class="op__argument-text">${name === "input" ? line(argument) : name === "paste" ? lines(argument, atoms, uses) : escape(argument)}</span>`
    return `<div class="op__argument"><kbd class="op__act-name">${escape(name)}</kbd>${shown}</div>`
  })
  return `<div class="op__arguments">${shortcuts(names)}${rows.join("")}</div>`
}

// `embed(format, slot=row)` makes an atom whose id the fixture names only
// in the document after it, with an empty value and its uses under its
// key. A reference there to no atom is that atom, in the order the acts
// run.
function minted(when, doc, atoms, uses) {
  const made = parsed(when)
    .filter(({name, argument}) => name === "embed" && argument !== undefined)
    .map(({argument}) => {
      const [format, ...slots] = argument.split(",").map(part => part.trim())
      return {format, slots: slots.filter(Boolean).map(pair => pair.split("="))}
    })
  const unknown = doc.blocks
    .flatMap(block => block.content.marks)
    .filter(mark => name(mark.kind) === "Ref" && atoms[mark.kind._0] === undefined)
    .map(mark => mark.kind._0)
  const found = {...atoms}
  const used = {...uses}
  ;[...new Set(unknown)].forEach((id, index) => {
    const one = made[index]
    if (one) {
      found[id] = {format: one.format, value: ""}
      one.slots.forEach(([slot, row]) => (used[`${id}.${slot}`] = row))
    }
  })
  return {atoms: found, uses: used}
}

function card(example, feature) {
  for (const field of ["scenario", "before", "when", "after"]) {
    if (example[field] === undefined) {
      throw new Error(`An operation scenario says no ${field} (${feature})`)
    }
  }
  const before = read(example.before).doc
  const after = read(example.after).doc
  const atoms = example.atoms ?? {}
  const uses = example.uses ?? {}
  const made = minted(example.when, after, example.atomsAfter ?? atoms, example.usesAfter ?? uses)
  return [
    `<figure class="op" id="${slugify(example.scenario)}">`,
    `<figcaption class="op__head"><span class="op__title">${escape(example.scenario)}</span><span class="op__feature">${escape(feature)}</span></figcaption>`,
    '<div class="op__grid">',
    `<section class="op__side op__side--before"><p class="op__label">Before</p>${tree(before, atoms, uses)}</section>`,
    `<div class="op__act">${acts(example.when)}</div>`,
    `<section class="op__side op__side--after"><p class="op__label">After</p>${tree(after, made.atoms, made.uses)}</section>`,
    "</div>",
    arguments_(example.when, atoms, uses, example.shortcuts),
    example.copied === undefined ? "" : copiedRow(example.copied),
    "</figure>",
  ].join("")
}

// What `copy` or `cut` writes to the clipboard, as the lines of a file.
function copiedRow(copied) {
  const shown = copied === "" ? '<span class="tree__empty">nothing</span>' : fileLines(copied)
  return `<div class="op__arguments"><div class="op__argument"><kbd class="op__act-name">copied</kbd>${shown}</div></div>`
}

// A file, one row for each line, so a blank line keeps its height. A carriage
// return shows, and so does a last line with no line break. Given the file
// before an edit, a line that file does not hold is marked.
function fileLines(text, before) {
  const lines = text.split("\n")
  const ended = lines.at(-1) === ""
  if (ended) lines.pop()
  if (lines.length === 0) return '<span class="tree__empty">an empty file</span>'
  const known = before?.split("\n")
  const rows = lines.map(line => {
    const changed = known && !known.includes(line) ? " op__line--changed" : ""
    const shown = line.endsWith("\r")
      ? `${escape(line.slice(0, -1))}<span class="op__end">␍</span>`
      : escape(line)
    return `<span class="op__line${changed}">${shown}</span>`
  })
  const end = ended ? "" : '<span class="op__end">no line break at the end</span>'
  return `<div class="op__file">${rows.join("")}${end}</div>`
}

// The blocks a scenario says the file reads into, drawn from the port's rows
// as the editor reads them. A bar in an opaque source is text, not the caret.
function fileBlocks(rows, atoms) {
  const literal = Object.fromEntries(Object.entries(atoms ?? {}).map(([id, atom]) => [id, {...atom, literal: true}]))
  const doc = Storage.read({
    id: "page",
    blocks: rows.map((row, index) => [String.fromCharCode(97 + index), row]),
    atoms: Object.entries(literal).map(([id, {format, value}]) => ({id, format, value, placement: {}})),
    uses: [],
  })
  return rows.length === 0 ? '<span class="tree__empty">no block</span>' : tree(doc, literal, {})
}

const side = (label, body, place) =>
  `<section class="op__side op__side--${place}"><p class="op__label">${label}</p>${body}</section>`

const plate = (left, key, right) =>
  `<div class="op__grid">${side("File", left, "before")}<div class="op__act"><span class="op__key" aria-hidden="true">${key}</span></div>${right}</div>`

const argument = (name, shown) =>
  `<div class="op__argument"><kbd class="op__act-name">${name}</kbd><span class="op__argument-text">${escape(shown)}</span></div>`

function editRow(edit) {
  const place = edit.after !== undefined ? `after ${edit.after}` : `before ${edit.before}`
  if (edit.replace !== undefined) return argument("replace", `${edit.replace}  →  ${edit.with}`)
  if (edit.move !== undefined) return argument("move", `${edit.move}\n${place}`)
  if (edit.add !== undefined) return argument("add", `${edit.add}\n${place}`)
  if (edit.remove !== undefined) return argument("remove", edit.remove)
  throw new Error(`An edit is replace, add, move or remove: ${JSON.stringify(edit)}`)
}

// The value an encoder reads from a frontmatter: one row for each key, its
// value as JSON. `none` is no value.
function valueRows(value) {
  if (value === "none") return '<p class="op__same">No value</p>'
  const rows = Object.entries(value).map(
    ([key, field]) =>
      `<div class="op__argument"><span class="op__act-name">${escape(key)}</span><span class="op__argument-text">${escape(JSON.stringify(field))}</span></div>`,
  )
  return `<div class="op__value">${rows.join("")}</div>`
}

const spelt = value => JSON.stringify(value, null, 1).replace(/\n\s*/g, " ")

// A file scenario: the file beside the editor's blocks, the file beside the
// file an edit writes, or, with neither, the file that writes back as it was.
// A frontmatter scenario names its encoder: the file beside the value it
// reads, or beside the file that a new value writes.
function fileCard(example, feature) {
  const {scenario, file, blocks, atoms, edits, written, own, encoder, value, write} = example
  const left = fileLines(file)
  const same = '<p class="op__same">The same bytes</p>'
  const writes = edits ?? write
  const plates = [
    blocks !== undefined ? plate(left, "⇄", side("Editor blocks", fileBlocks(blocks, atoms), "after")) : "",
    value !== undefined ? plate(left, "⇄", side("Value", valueRows(value), "after")) : "",
    writes !== undefined ? plate(left, "✎", side("Written", fileLines(written, file), "after")) : "",
    blocks === undefined && writes === undefined && value === undefined
      ? plate(left, "⇄", side("Written", same, "after"))
      : "",
  ]
  const rows = [
    ...(own ? [argument("host", own.join(", "))] : []),
    ...(encoder ? [argument("encoder", encoder)] : []),
    ...(edits ?? []).map(editRow),
    ...(write ? [argument("write", spelt(write))] : []),
  ]
  return [
    `<figure class="op" id="${slugify(scenario)}">`,
    `<figcaption class="op__head"><span class="op__title">${escape(scenario)}</span><span class="op__feature">${escape(feature)}</span></figcaption>`,
    ...plates,
    rows.length ? `<div class="op__arguments">${rows.join("")}</div>` : "",
    "</figure>",
  ].join("")
}

const fixtures = new URL("../../packages/editor/src/design/operations/", import.meta.url)

export function operations(name) {
  const source = readFileSync(new URL(`${name.trim()}.yaml`, fixtures), "utf8")
  const fixture = parse(source)
  if (!fixture || typeof fixture.feature !== "string" || !Array.isArray(fixture.examples)) {
    throw new Error("An operations fixture holds a feature and its examples")
  }
  // A blank line would end the HTML block in the page's markdown.
  return fixture.examples
    .map(example => (example.file === undefined ? card : fileCard)(example, fixture.feature))
    .map(html => html.replaceAll("\n", "&#10;"))
    .join("\n")
}
