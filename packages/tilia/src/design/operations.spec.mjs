// The model's operation fixtures, run in the browser. Each scenario loads
// its `before` into the dev page, turns each act into keys, and reads the
// document back in the notation. A scenario an act cannot drive from a
// keyboard is skipped and says so.

import {readdirSync, readFileSync} from "node:fs"
import {expect, test} from "@playwright/test"
import {parse} from "yaml"
import {read, write} from "@epure/editor/src/domain/feature/Notation.mjs"

const dir = new URL("../../../editor/src/design/operations/", import.meta.url)
const actLine = /^(\w+|->|<-)(?:\((.*)\))?$/s

const keys = {
  backspace: "Backspace",
  delete: "Delete",
  enter: "Enter",
  "->": "ArrowRight",
  "<-": "ArrowLeft",
  bold: "ControlOrMeta+b",
  italic: "ControlOrMeta+i",
  code: "ControlOrMeta+e",
  moveUp: "ControlOrMeta+Shift+ArrowUp",
  moveDown: "ControlOrMeta+Shift+ArrowDown",
  paragraph: "ControlOrMeta+Alt+Digit0",
  item: "ControlOrMeta+Shift+Digit8",
  numbered: "ControlOrMeta+Shift+Digit7",
  display: "ControlOrMeta+Alt+Digit4",
  escape: "Escape",
  tab: "Tab",
  shiftTab: "Shift+Tab",
  cmdEnter: "ControlOrMeta+Enter",
  shiftEnter: "Shift+Enter",
  up: "ArrowUp",
  down: "ArrowDown",
  rowBelow: "Control+Alt+ArrowDown",
  rowAbove: "Control+Alt+ArrowUp",
  columnRight: "Control+Alt+ArrowRight",
  columnLeft: "Control+Alt+ArrowLeft",
  deleteRow: "Control+Alt+Backspace",
  deleteColumn: "Control+Alt+Shift+Backspace",
  undo: "ControlOrMeta+z",
  redo: "ControlOrMeta+Shift+z",
}

// Copy, cut and paste as the clipboard events the browser fires, with a
// clipboard of their own, so a run never touches the system's. `copied`
// is what the last copy or cut wrote as text.
const clipboardActs = ["copy", "cut", "paste", "pasteText"]

async function clipboard(page, {name, argument}) {
  await page.evaluate(
    ([name, argument]) => {
      const target = document.activeElement.shadowRoot?.activeElement ?? document.activeElement
      if (name === "copy" || name === "cut") {
        const clipboardData = new DataTransfer()
        target.dispatchEvent(new ClipboardEvent(name, {clipboardData, bubbles: true, cancelable: true}))
        window.copied = clipboardData.getData("text/plain")
      } else {
        const dataTransfer = new DataTransfer()
        dataTransfer.setData("text/plain", name === "paste" ? window.copied ?? "" : argument)
        target.dispatchEvent(
          new InputEvent("beforeinput", {inputType: "insertFromPaste", dataTransfer, bubbles: true, cancelable: true}),
        )
      }
    },
    [name, argument],
  )
}

// The atoms of a scenario, with the box's caret: a pipe in an atom's
// string value is the caret, as the model's harness reads it. An atom
// without a placement has an empty one.
const atomsOf = given => {
  const atoms = {}
  let editing = null
  for (const [id, written] of Object.entries(given ?? {})) {
    const atom = {placement: {}, ...written}
    const at = typeof atom.value === "string" ? atom.value.indexOf("|") : -1
    if (at === -1) atoms[id] = atom
    else {
      editing = {atom: id, offset: at}
      atoms[id] = {...atom, value: atom.value.replace("|", "")}
    }
  }
  return {atoms, editing}
}

// `heading(n)` is Cmd+Alt and the digit of its level.
const keyFor = ({name, argument}) => (name === "heading" ? `ControlOrMeta+Alt+Digit${argument}` : keys[name])

const acts = when => (Array.isArray(when) ? when : [when]).map(said => {
  const found = actLine.exec(String(said).trim())
  return {name: found[1], argument: found[2]}
})

// Sets the DOM selection inside one block from plain-text offsets. An atom
// counts as its reference, an offset at its edge is the position beside
// it, and a zero-width space counts as nothing. On the page of block
// editors, each editor is its own block, and block `a` is the first editor,
// `b` the second. Inside a shadow root, the editors and their selection are
// the root's.
const select = ({id, from, to, lone, shadow}) => {
  const scope = shadow ? document.querySelector("#block-host").shadowRoot : document
  const block = lone
    ? [...scope.querySelectorAll("[data-editor]")][id.charCodeAt(0) - 97]
    : scope.querySelector(`#block-${id}`)
  const zwsp = "\u200b"
  const units = []
  const walk = node => {
    if (node.nodeType === 3) units.push({node, length: node.nodeValue.replaceAll(zwsp, "").length})
    else if (node.dataset && node.dataset.atom !== undefined) units.push({node, length: node.dataset.atom.length, atom: true})
    else [...node.childNodes].forEach(walk)
  }
  walk(block)
  const rawIndex = (node, count) => {
    let index = 0
    let seen = 0
    while (seen < count && index < node.nodeValue.length) {
      if (node.nodeValue[index] !== zwsp) seen++
      index++
    }
    return index
  }
  const beside = (atom, after) => {
    const sibling = after ? atom.nextSibling : atom.previousSibling
    if (sibling && sibling.nodeType === 3) return [sibling, after ? 0 : sibling.nodeValue.length]
    return [atom.parentNode, [...atom.parentNode.childNodes].indexOf(atom) + (after ? 1 : 0)]
  }
  const at = offset => {
    let before = 0
    for (const unit of units) {
      if (unit.atom) {
        if (offset <= before) return beside(unit.node, false)
        if (offset <= before + unit.length) return beside(unit.node, true)
      } else if (before + unit.length >= offset) return [unit.node, rawIndex(unit.node, offset - before)]
      before += unit.length
    }
    const last = units.at(-1)
    if (!last) return [block, 0]
    return last.atom ? beside(last.node, true) : [last.node, last.node.nodeValue.length]
  }
  const [a, ao] = at(from)
  const [f, fo] = at(to)
  scope.getSelection().setBaseAndExtent(a, ao, f, fo)
}

const settle = page => page.evaluate(() => new Promise(done => setTimeout(done, 25)))

// The document the page holds now, read through the hook.
const current = async (page, {lone}) =>
  read(await page.evaluate(() => window.editor.notation(true)), false, lone).doc

const focused = doc => {
  const {anchor, focus} = doc.selection
  const index = id => doc.blocks.findIndex(block => block.id === id)
  const [start, stop] = [anchor, focus].sort((a, b) => index(a.block) - index(b.block) || a.offset - b.offset)
  return {id: focus.block, lo: start.block === focus.block ? start.offset : 0, hi: stop.block === focus.block ? stop.offset : focus.offset}
}

// `input(...)` as keys: the span that changed, bounded by the old
// selection and the new one the way the model bounds it, selected and
// typed over.
// With the caret in a callout's start, a code block or a table, the argument
// is the line of the text the caret is in, and the other lines stay. A range
// over several cells stays selected and is typed over.
async function typeInput(page, argument, where) {
  const doc = await current(page, where)
  const {id, lo, hi} = focused(doc)
  const here = doc.blocks.find(block => block.id === id)
  const old = here.content.text
  const given = read(argument, true).doc
  const typed = given.blocks[0].content.text
  const table = here.form === "Row" || here.form?.TAG === "Table"
  if (table && old.slice(lo, hi).includes("\n")) {
    await page.keyboard.type(typed)
    return
  }
  const plain = here.form?.TAG === "Callout" || here.form?.TAG === "Code" || table
  const lineStart = old.slice(0, lo).lastIndexOf("\n") + 1
  const end = old.indexOf("\n", lo)
  const lineEnd = end === -1 ? old.length : end
  const next = plain ? old.slice(0, lineStart) + typed + old.slice(lineEnd) : typed
  const shift = plain ? lineStart : 0
  const {anchor, focus} = given.selection
  const [caretLo, caretHi] = [anchor.offset, focus.offset].sort((a, b) => a - b).map(at => at + shift)
  let prefix = 0
  const limit = Math.min(lo, caretLo, old.length, next.length)
  while (prefix < limit && old[prefix] === next[prefix]) prefix++
  let suffix = 0
  const most = Math.min(old.length - hi, next.length - caretHi, Math.min(old.length, next.length) - prefix)
  while (suffix < most && old[old.length - 1 - suffix] === next[next.length - 1 - suffix]) suffix++
  const from = prefix
  const to = old.length - suffix
  const inserted = next.slice(prefix, next.length - suffix)
  await page.evaluate(select, {id, from, to, ...where})
  await settle(page)
  if (inserted === "") await page.keyboard.press("Backspace")
  else await page.keyboard.type(inserted)
}

async function click(page, argument, where) {
  const doc = await current(page, where)
  const id = doc.selection ? doc.selection.focus.block : doc.blocks[0].id
  const offset = read(argument, true).doc.selection.focus.offset
  await page.evaluate(select, {id, from: offset, to: offset, ...where})
}

// The two parts of an argument, parted by the first comma and space.
const twoParts = argument => {
  const at = argument.indexOf(", ")
  return [argument.slice(0, at), argument.slice(at + 2)]
}

// `edit(id, text)` as the box's source replaced. When the box is open the
// source is typed over in place; otherwise a click on the atom opens it,
// and Escape closes it after.
async function editAtom(page, argument, open) {
  const [id, text] = twoParts(argument)
  if (!open) await page.click(`[data-ref="${id}"]`)
  await page.waitForSelector(".box__source")
  await page.keyboard.press("ControlOrMeta+a")
  await page.keyboard.type(text)
  if (!open) await page.keyboard.press("Escape")
}

// `insert(latex, text)` as Cmd+M, the source typed into the box, and Escape.
// Where the model takes no atom, Cmd+M opens no box and is pressed alone.
async function insertAtom(page, argument) {
  const [, text] = twoParts(argument)
  await page.keyboard.press("ControlOrMeta+m")
  await page.waitForSelector(".box__source")
  await page.keyboard.type(text)
  await page.keyboard.press("Escape")
}

const drivable = when =>
  acts(when).every(
    act =>
      keyFor(act) ||
      act.name === "input" ||
      act.name === "click" ||
      act.name === "edit" ||
      (clipboardActs.includes(act.name) && !(act.name === "paste" && act.argument !== undefined)) ||
      (act.name === "insert" && act.argument.startsWith("latex, ")),
  )

for (const file of readdirSync(dir).filter(name => name.endsWith(".yaml"))) {
  const fixture = parse(readFileSync(new URL(file, dir), "utf8"))
  test.describe(fixture.feature, () => {
    for (const example of fixture.examples) {
      // The dev page holds the markdown shortcuts only, so a scenario that
      // names its own list runs in the model alone.
      const run = drivable(example.when) && !example.shortcuts ? test : test.skip
      // A block editor runs on the page of block editors at `/?block`, and
      // again in the same page inside a shadow root, as a host such as maia
      // draws it.
      const places = example.block ? [{lone: true, shadow: false}, {lone: true, shadow: true}] : [{lone: false, shadow: false}]
      for (const where of places) {
        run(example.scenario + (where.shadow ? " inside a shadow root" : ""), async ({page}) => {
          const url = where.shadow ? "/?block&shadow" : where.lone ? "/?block" : "/"
          await page.goto(url, {waitUntil: "domcontentloaded"})
          // An empty block editor draws nothing wide, so it is attached, not
          // visible.
          await page.waitForSelector(example.block ? "[data-editor]" : "#block-a", {state: "attached"})
          await page.locator(example.block ? "[data-editor]" : ".editor").focus()
          const {atoms, editing} = atomsOf(example.atoms)
          await page.evaluate(
            ([source, atoms, editing]) => window.editor.load(source, atoms, editing),
            [example.before, atoms, editing],
          )
          await settle(page)
          for (const act of acts(example.when)) {
            const {name, argument} = act
            if (name === "input") await typeInput(page, argument, where)
            else if (name === "click") await click(page, argument, where)
            else if (name === "edit") await editAtom(page, argument, editing !== null)
            else if (name === "insert" && (example.block || example.before === example.after))
              await page.keyboard.press("ControlOrMeta+m")
            else if (name === "insert") await insertAtom(page, argument)
            else if (clipboardActs.includes(name)) await clipboard(page, act)
            else await page.keyboard.press(keyFor(act))
            await settle(page)
          }
          const after = read(example.after, false, example.block ?? false)
          const expected = write(after.doc, after.labeled)
          const got = await page.evaluate(labels => window.editor.notation(labels), after.labeled)
          expect(got).toBe(expected)
          if (example.copied !== undefined)
            expect(await page.evaluate(() => window.copied ?? "")).toBe(example.copied)
          if (example.atomsAfter) {
            const wanted = atomsOf(example.atomsAfter)
            expect(await page.evaluate(() => window.editor.atoms())).toEqual(wanted.atoms)
            expect((await page.evaluate(() => window.editor.editing())) ?? null).toEqual(wanted.editing)
          }
        })
      }
    }
  })
}
