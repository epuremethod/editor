// The croquis's dev server: `radif dev` on `.data`, the ReScript built, and
// vite in front. The croquis stores the root `Section`, so it defines no
// model. One command, and the first lines print where
// Ben opens and the link Aisha joins with. Aisha's sign-in code is printed
// below them when she asks for it.

import * as Root from "@radif/types/src/RadifRoot.res.mjs"
import {execFileSync, spawn} from "node:child_process"
import {readFileSync} from "node:fs"
import path from "node:path"
import {fileURLToPath} from "node:url"
import {remember} from "./ports.mjs"

const here = path.dirname(fileURLToPath(import.meta.url))
const pkg = path.resolve(here, "../..")
const data = path.join(pkg, ".data")
const radif = path.join(pkg, "node_modules/@radif/server/bin/radif.mjs")
const ports = await remember()

// `radif dev` in the foreground; the first line carries the founder's
// session, and what it prints after reaches the console.
function serve() {
  const args = [radif, "dev", data, "--port", String(ports.radif)]
  const child = spawn("node", args, {stdio: ["ignore", "pipe", "inherit"]})
  const line = new Promise((resolve, reject) => {
    let said = ""
    let heard = false
    child.stdout.on("data", chunk => {
      if (heard) return process.stdout.write(chunk)
      said += chunk
      const match = said.match(/^dev .* on (\d+) session=(\S+)\n?/m)
      if (!match) return
      heard = true
      resolve(match[2])
      process.stdout.write(said.slice(match.index + match[0].length))
    })
    child.on("exit", code => reject(new Error(`radif dev left with ${code}: ${said}`)))
  })
  return {child, line}
}

// A link for many uses to the founder's Domain, at `read`. The Domain
// is a child of the workspace, which is the founder's Personal node.
async function linked(session) {
  const dev = JSON.parse(readFileSync(path.join(data, "dev.json"), "utf8"))
  const ask = async (route, init = {}) => {
    const response = await fetch(`http://127.0.0.1:${ports.radif}${route}`, {
      ...init,
      headers: {Authorization: session, "Content-Type": "application/json"},
    })
    const text = await response.text()
    if (!response.ok) throw new Error(`${route} answered ${response.status}: ${text}`)
    return JSON.parse(text)
  }
  const pulled = await ask("/query?pull=0")
  const domains = new Set(
    pulled.entities
      .map(entity => entity[Root.entity])
      .filter(entity => entity[Root.Entity.klass] === Root.domain)
      .map(entity => entity[Root.Entity.id]),
  )
  const edge = pulled.edges.find(edge => edge.from === dev.workspace && domains.has(edge.to))
  if (!edge) throw new Error("the workspace reaches no Domain")
  const {link} = await ask("/membership", {
    method: "POST",
    body: JSON.stringify({path: [dev.account, dev.workspace, edge.to], level: "read", many: true}),
  })
  return link
}

const served = serve()
const session = await served.line
const link = await linked(session)

execFileSync("pnpm", ["rescript"], {cwd: pkg, stdio: "inherit"})
const vite = spawn("pnpm", ["vite"], {cwd: pkg, stdio: ["ignore", "inherit", "inherit"]})

const leaving = () => {
  vite.kill("SIGTERM")
  served.child.kill("SIGTERM")
  process.exit(0)
}
process.on("SIGINT", leaving)
process.on("SIGTERM", leaving)

console.log(`\nBen:   http://ben.localhost:${ports.page}/?radif-session=${session}`)
console.log(`Aisha: http://aisha.localhost:${ports.page}/?radif-link=${link}\n`)
