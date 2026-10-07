// The croquis's two ports, drawn free on the first launch and saved, so the
// page keeps one address and never collides with another project. A saved
// port is never replaced: when something else holds it, the launch fails.

import {readFileSync, writeFileSync} from "node:fs"
import {createServer} from "node:net"
import path from "node:path"
import {fileURLToPath} from "node:url"

const here = path.dirname(fileURLToPath(import.meta.url))
const file = path.resolve(here, "../../.ports.json")

export function saved() {
  try {
    return JSON.parse(readFileSync(file, "utf8"))
  } catch {
    throw new Error(`no croquis ports in ${file}: launch with "pnpm dev" first`)
  }
}

function draw() {
  return new Promise((resolve, reject) => {
    const server = createServer()
    server.once("error", reject)
    server.listen(0, "127.0.0.1", () => {
      const {port} = server.address()
      server.close(() => resolve(port))
    })
  })
}

export async function remember() {
  try {
    return saved()
  } catch {
    const page = await draw()
    let radif = await draw()
    while (radif === page) radif = await draw()
    const ports = {page, radif}
    writeFileSync(file, `${JSON.stringify(ports, null, 2)}\n`)
    return ports
  }
}
