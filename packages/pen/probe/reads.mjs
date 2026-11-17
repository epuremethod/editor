// Reads the journal of an app (probe/proc-watch.js) and reports what the
// page did around each freeze of the pencil. A contact is the pen's events
// from its down to its up or its cancel. A silent touch is a stop of the
// pencil's hover, as for a touch, with no contact.

const presses = (point) => point.p > 0 || point.b !== 0

const grow = (box, x, y) => {
  box[0] = Math.min(box[0], x)
  box[1] = Math.min(box[1], y)
  box[2] = Math.max(box[2], x)
  box[3] = Math.max(box[3], y)
}

export const contactsOf = (lines) => {
  const contacts = []
  const open = new Map()
  const opens = (line, point, flags) => {
    const contact = {
      id: line.id,
      kind: line.pt,
      t0: point.ts,
      t1: point.ts,
      box: [point.x, point.y, point.x, point.y],
      len: 0,
      last: point,
      points: 1,
      on: line.on ?? 'page',
      delay: line.t - line.ts,
      end: 'open',
      ...flags,
    }
    open.set(line.id, contact)
    contacts.push(contact)
    return contact
  }
  const adds = (contact, point) => {
    if (point.ts < contact.last.ts) return
    contact.hole = Math.max(contact.hole ?? 0, point.ts - contact.last.ts)
    contact.len += Math.hypot(point.x - contact.last.x, point.y - contact.last.y)
    grow(contact.box, point.x, point.y)
    contact.last = point
    contact.t1 = point.ts
    contact.points += 1
  }
  const closes = (id, end, ts) => {
    const contact = open.get(id)
    if (!contact) return
    contact.end = end
    if (ts !== undefined) contact.t1 = Math.max(contact.t1, ts)
    open.delete(id)
  }
  for (const line of lines) {
    if (line.k !== 'ev' || line.pt === 'touch') continue
    const self = { ts: line.ts, x: line.x, y: line.y, p: line.p, b: line.b }
    if (line.n === 'down') {
      // One pen writes: its new down ends each contact that had no up.
      for (const [id, contact] of open) if (contact.kind === line.pt) closes(id, 'no up')
      opens(line, self, {})
    } else if (line.n === 'move') {
      const points = line.c ? line.c.map(([ts, x, y, p, b]) => ({ ts, x, y, p, b })) : [self]
      for (const point of points) {
        const contact = open.get(line.id)
        if (presses(point)) {
          if (contact) {
            adds(contact, point)
            contact.delay = Math.max(contact.delay, line.t - line.ts)
          } else if (line.pt !== 'mouse' || point.b !== 0) {
            opens(line, point, { noDown: true })
          }
        } else if (contact) {
          closes(line.id, 'no up, pressure gone', point.ts)
        }
      }
    } else if (line.n === 'up') {
      const contact = open.get(line.id)
      if (contact) adds(contact, self)
      closes(line.id, 'up', line.ts)
    } else if (line.n === 'cancel') {
      closes(line.id, 'cancel', line.ts)
    }
  }
  return contacts
}


/** What an app's journal holds (proc's src/view/watch.js): the pen's
 * contacts and their holes, the late frames, and what kept the page busy. */
export const watchReport = (log) => {
  const lines = log.lines
  const contacts = contactsOf(lines).filter((contact) => contact.on === 'page')
  const holes = contacts.filter((contact) => (contact.hole ?? 0) > 60)
  const frames = lines.filter((line) => line.k === 'frame')
  const longs = lines.filter((line) => line.k === 'long')
  const sent = lines.filter((line) => line.k === 'sent')
  const events = lines.filter((line) => line.k === 'ev' && line.pt === 'pen')
  const late = events.filter((line) => line.t - line.ts > 100)
  const worst = (list) => Math.round(list.reduce((most, value) => Math.max(most, value), 0))
  const out = []
  out.push(`${log.meta?.label ?? ''} · ${log.meta?.page ?? ''} · ${log.meta?.ua ?? ''}`)
  const span = events.length > 0 ? (events.at(-1).t - events[0].t) / 1000 : 0
  out.push(`${contacts.length} contacts in ${span.toFixed(0)} s · with a hole ${holes.length} (worst ${worst(holes.map((contact) => contact.hole))} ms)`)
  out.push(`late events ${late.length} (worst ${worst(late.map((line) => line.t - line.ts))} ms) · frames over 50 ms ${frames.length} (worst ${worst(frames.map((frame) => frame.gap))} ms, over 100 ms ${frames.filter((frame) => frame.gap > 100).length}, over 300 ms ${frames.filter((frame) => frame.gap > 300).length})`)
  // The pencil's hover stops as for a touch, and no contact came.
  const silent = []
  {
    let before
    let inside = false
    for (const line of events) {
      if (line.n === 'down') inside = true
      if (line.n === 'up' || line.n === 'cancel') inside = false
      const hovers = !inside && line.n === 'move' && line.p === 0 && line.b === 0
      if (hovers && before) {
        const gap = line.ts - before.ts
        const moved = Math.hypot(line.x - before.x, line.y - before.y)
        if (gap >= 90 && gap <= 600 && moved < 100 && moved >= 2) silent.push(before.t)
      }
      before = hovers ? line : undefined
    }
  }
  const runs = []
  for (const t of silent) {
    if (runs.length > 0 && t - runs.at(-1).at(-1) < 1000) runs.at(-1).push(t)
    else runs.push([t])
  }
  out.push(`silent touches ${silent.length}`)
  for (const run of runs.filter((one) => one.length >= 3)) {
    const save = sent.filter((line) => line.t >= run[0] - 1500 && line.t <= run[0] + 300).at(-1)
    out.push(`  FREEZE: ${run.length} touches with no contact, from ${(run[0] / 1000).toFixed(1)} s to ${(run.at(-1) / 1000).toFixed(1)} s${save ? `, a save was sent at ${(save.t / 1000).toFixed(1)} s` : ''}`)
    // What the page did from 1.5 s before the freeze to 0.5 s into it, and
    // the touch events inside it.
    for (const line of lines) {
      if (line.t < run[0] - 1500 || line.t > run.at(-1) + 1200) continue
      const early = line.t <= run[0] + 500
      const at = `    ${((line.t - run[0]) / 1000).toFixed(2).padStart(6)} s  `
      if (line.k === 'ev' && (line.n !== 'move' || line.pt !== 'pen')) {
        if (line.n !== 'move') out.push(`${at}${line.pt} ${line.n}${line.on ? ` on ${line.on}` : ''}`)
      } else if (line.k === 'touch') out.push(`${at}touch${line.n} ${line.types.join(',')} open ${line.open} on ${line.on}`)
      else if (line.k === 'other') out.push(`${at}${line.n} on ${line.on}`)
      else if (!early) continue
      else if (line.k === 'sent' || line.k === 'heard') out.push(`${at}${line.k} ${line.bytes} bytes`)
      else if (line.k === 'dom') out.push(`${at}dom ${line.n}: ${line.what.join(' | ').slice(0, 200)}`)
      else if (line.k === 'long') out.push(`${at}${Math.round(line.ms)} ms ${line.what.slice(0, 70)}`)
      else if (line.k === 'frame') out.push(`${at}frame late ${Math.round(line.gap)} ms`)
    }
  }
  out.push(`saves sent ${sent.length} (largest ${worst(sent.map((line) => line.bytes))} bytes)`)
  // A late frame is "after a save" when a save was sent in the 400 ms before it ended.
  const afterSave = frames.filter((frame) => sent.some((line) => line.t >= frame.t - frame.gap - 400 && line.t <= frame.t))
  out.push(`late frames just after a save ${afterSave.length} of ${frames.length}`)
  const groups = new Map()
  for (const line of longs) {
    const group = groups.get(line.what) ?? { n: 0, total: 0, worst: 0 }
    group.n += 1
    group.total += line.ms
    group.worst = Math.max(group.worst, line.ms)
    groups.set(line.what, group)
  }
  out.push(`callbacks of 25 ms or more: ${longs.filter((line) => line.ms >= 25).length}`)
  for (const [what, group] of [...groups].sort((a, b) => b[1].total - a[1].total).slice(0, 12))
    out.push(`  ${String(group.n).padStart(4)} × worst ${Math.round(group.worst)} ms, total ${Math.round(group.total)} ms  ${what.slice(0, 120)}`)
  // The late frames with no long callback in them: the browser's own work.
  const bare = frames.filter((frame) => frame.gap > 100 && !longs.some((line) => line.t >= frame.t - frame.gap - 20 && line.t <= frame.t))
  out.push(`frames over 100 ms with no long callback in them: ${bare.length} (worst ${worst(bare.map((frame) => frame.gap))} ms)`)
  for (const contact of holes.slice(0, 15)) {
    const busy = longs.filter((line) => line.t + line.ms >= contact.t0 - 50 && line.t <= contact.t1 + 50).map((line) => `${Math.round(line.ms)} ms ${line.what.slice(0, 50)}`)
    const save = sent.find((line) => line.t >= contact.t0 - 600 && line.t <= contact.t1)
    out.push(`  hole of ${Math.round(contact.hole)} ms at ${(contact.t0 / 1000).toFixed(1)} s${save ? `, save sent ${Math.round(contact.t0 - save.t)} ms before the contact` : ''}${busy.length ? ` · ${busy.join('; ')}` : ''}`)
  }
  return out.join('\n')
}
