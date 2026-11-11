// Dead keys as Chrome composes them on macOS: the dead key's keydown, the
// accent waiting in the DOM, the next key's keydown inside the composition,
// then what the two make. Each scenario loads its `before` into the dev
// page and reads the document back in the notation.

import {expect, test} from "@playwright/test"
import {read, write} from "@epure/editor/src/domain/feature/Notation.res.mjs"

const acute = {dead: "´", next: "e", made: "é"}

const examples = [
  {
    scenario: "a dead key and a letter at the end of a cell make one letter",
    before: "¦= Poincar| ¦= Duality ¦",
    keys: [acute],
    after: "¦= Poincaré| ¦= Duality ¦",
  },
  {
    scenario: "a dead key and a letter at the start of a cell make one letter",
    before: "¦= Sheaf ¦= |tale space ¦",
    keys: [acute],
    after: "¦= Sheaf ¦= é|tale space ¦",
  },
  {
    scenario: "a dead key and a letter inside a cell make one letter",
    before: "¦= Fr|chet ¦= Metric ¦",
    keys: [acute],
    after: "¦= Fré|chet ¦= Metric ¦",
  },
  {
    scenario: "a dead key and a letter at the end of a paragraph make one letter",
    before: "The sphere of Poincar|",
    keys: [acute],
    after: "The sphere of Poincaré|",
  },
  {
    scenario: "dead backticks around a letter make a code span",
    before: "The set |",
    keys: [{dead: "`", next: "u", made: "`U"}, {dead: "`", next: " ", made: "` "}],
    after: "The set `U` |",
  },
  {
    scenario: "a dead backtick pressed twice closes a code span",
    before: "The set |",
    keys: [{dead: "`", next: "f", made: "`f"}, "oo", {dead: "`", next: "`", made: "`"}, " is open"],
    after: "The set `foo` is open|",
  },
  {
    scenario: "dead backticks around a letter make a code span in a cell",
    before: "¦= The set | ¦= Closed ¦",
    keys: [{dead: "`", next: "u", made: "`U"}, {dead: "`", next: " ", made: "` "}],
    after: "¦= The set `U` | ¦= Closed ¦",
  },
]

const settle = page => page.evaluate(() => new Promise(done => setTimeout(done, 25)))

for (const example of examples) {
  test(example.scenario, async ({page}) => {
    await page.goto("/", {waitUntil: "domcontentloaded"})
    await page.waitForSelector("#block-a", {state: "attached"})
    await page.locator(".editor").focus()
    await page.evaluate(source => window.editor.load(source, {}, null), example.before)
    await settle(page)
    const cdp = await page.context().newCDPSession(page)
    const press = async key => {
      await cdp.send("Input.dispatchKeyEvent", {type: "rawKeyDown", key})
      await cdp.send("Input.dispatchKeyEvent", {type: "keyUp", key})
    }
    const compose = text =>
      cdp.send("Input.imeSetComposition", {text, selectionStart: text.length, selectionEnd: text.length})
    for (const step of example.keys) {
      if (typeof step === "string") {
        await page.keyboard.type(step)
        continue
      }
      await press("Dead")
      await compose(step.dead)
      await settle(page)
      await press(step.next)
      await compose(step.made)
      await settle(page)
      await cdp.send("Input.insertText", {text: step.made})
      await settle(page)
    }
    const after = read(example.after, false, false)
    const got = await page.evaluate(labels => window.editor.notation(labels), after.labeled)
    expect(got).toBe(write(after.doc, after.labeled))
  })
}
