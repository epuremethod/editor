// A temporary journal of what keeps the page busy, for the lost pen strokes
// (editor/packages/pen/probe). It records the pen's events, the frames that
// come late, and each callback that runs for 8 ms or more, with its kind.
// The lines go to proc's server every 5 s, which keeps them in
// <folder>/.proc/watch/<session>.ndjson (start.mjs, `/__watch`). It goes once the cause is fixed: remove this file and its script tag
// in index.html.

const lines = []
const session = new Date().toISOString().replace(/[:.]/g, '-')
const now = () => performance.now()
const round = (value) => Math.round(value * 10) / 10
let depth = 0

const named = (fn) => {
  const text = String(fn).replace(/\s+/g, ' ')
  return `${fn.name || ''} ${text.slice(0, 70)}`.trim()
}

/** Runs a callback and keeps its time when it is long. A callback inside
 * another counts once, for the outer one. */
const timed = (kind, fn) =>
  function (...args) {
    if (depth > 0) return fn.apply(this, args)
    depth += 1
    const at = now()
    try {
      return fn.apply(this, args)
    } finally {
      depth -= 1
      const ms = now() - at
      if (ms >= 8) lines.push({ k: 'long', t: round(at), ms: round(ms), what: `${kind}: ${named(fn)}` })
    }
  }

// The tests, as four buttons at the top of the page: a button reloads proc
// with `?t=2`, and each test sets some experiments.
const experiments = {
  slow: 'each socket message waits 2 s, out and in',
  nosend: 'no save goes to the socket',
  notouch: 'no touch listener answers the touches',
  nostartend: 'no listener answers touchstart and touchend',
  nomove: 'no listener answers touchmove and the gestures',
}
const dropped = {
  notouch: /^(touch|gesture)/,
  nostartend: /^touch(start|end)$/,
  nomove: /^(touchmove|gesture)/,
}
const tests = { 1: [], 4: ['notouch'], 5: ['nostartend'], 6: ['nomove'] }
const params = new URLSearchParams(location.search)
const test = tests[params.get('t')] ? Number(params.get('t')) : 1
const flags = new Set(tests[test])
const slow = flags.has('slow') ? 2000 : 0
const later = window.setTimeout.bind(window)

for (const name of ['setTimeout', 'setInterval', 'requestAnimationFrame', 'queueMicrotask']) {
  const original = window[name]
  window[name] = (fn, ...rest) => original(typeof fn === 'function' ? timed(name, fn) : fn, ...rest)
}

const wrapped = new WeakMap()
const add = EventTarget.prototype.addEventListener
const remove = EventTarget.prototype.removeEventListener
let penMoves = 0
EventTarget.prototype.addEventListener = function (kind, listener, options) {
  // The old pen library answers the move of a touch on its surface.
  if (kind === 'touchmove' && options && options.passive === false && this.classList?.contains('scribble__surface')) penMoves += 1
  if (options && options.passive === false && [...flags].some((flag) => dropped[flag]?.test(kind))) return
  if (typeof listener !== 'function') return add.call(this, kind, listener, options)
  if (!wrapped.has(listener)) wrapped.set(listener, timed(`on ${kind}`, listener))
  return add.call(this, kind, wrapped.get(listener), options)
}
EventTarget.prototype.removeEventListener = function (kind, listener, options) {
  return remove.call(this, kind, wrapped.get(listener) ?? listener, options)
}

// React's scheduler and the socket set `onmessage`.
for (const [owner, kind] of [[MessagePort.prototype, 'scheduler'], [WebSocket.prototype, 'socket message']]) {
  const property = Object.getOwnPropertyDescriptor(owner, 'onmessage')
  Object.defineProperty(owner, 'onmessage', {
    ...property,
    set(fn) {
      if (typeof fn !== 'function') return property.set.call(this, fn)
      const hears = timed(kind, fn)
      const heard = owner !== WebSocket.prototype ? hears : function (event) {
        lines.push({ k: 'heard', t: round(now()), bytes: String(event.data).length })
        return hears.call(this, event)
      }
      const late = slow > 0 && owner === WebSocket.prototype
      property.set.call(this, late ? (event) => later(() => heard.call(this, event), slow) : heard)
    },
  })
}
const send = WebSocket.prototype.send
WebSocket.prototype.send = function (data) {
  const at = now()
  const save = String(data).length > 500
  if (save) lines.push({ k: 'sent', t: round(at), bytes: String(data).length, slow, dropped: flags.has('nosend') })
  if (save && flags.has('nosend')) return
  if (slow > 0) later(() => this.readyState === 1 && send.call(this, data), slow)
  else send.call(this, data)
}

// The buttons, and a count of the pencil's touches that gave no contact.
const strip = document.createElement('div')
strip.style.cssText = 'position:fixed;top:calc(env(safe-area-inset-top, 0px) + 2px);left:50%;transform:translateX(-50%);z-index:1000;display:flex;gap:6px;align-items:center;font:12px ui-monospace,monospace;touch-action:manipulation;-webkit-user-select:none;user-select:none'
// The version of this journal and the pen library that the page runs: they
// show that the reload took.
const version = 'v7'
const versionSaid = document.createElement('span')
versionSaid.style.cssText = 'padding:5px 8px;border-radius:6px;font-weight:bold;color:#fff;background:#888'
versionSaid.textContent = version
strip.append(versionSaid)
later(() => {
  const fixed = penMoves === 0
  versionSaid.textContent = `${version} · pen ${fixed ? 'fixed' : 'old'}`
  versionSaid.style.background = fixed ? '#1a7f37' : '#c62828'
  lines.push({ k: 'other', t: round(now()), n: `pen ${fixed ? 'fixed' : 'old'}`, on: '' })
}, 2000)
for (const name of Object.keys(tests)) {
  const button = document.createElement('a')
  const on = Number(name) === test
  button.textContent = name
  button.title = tests[name].map((flag) => experiments[flag]).join(', ') || 'proc as it is'
  button.style.cssText = `padding:5px 14px;border-radius:6px;border:1px solid #888;cursor:pointer;${on ? 'background:#222;color:#fff;font-weight:bold' : 'background:#fff;color:#222'}`
  add.call(button, 'click', () => {
    location.href = `${location.pathname}?t=${name}${location.hash}`
  })
  strip.append(button)
}
const lostSaid = document.createElement('span')
lostSaid.style.cssText = 'padding:5px 8px;border-radius:6px;min-width:5em'
strip.append(lostSaid)
const restsSaid = document.createElement('span')
restsSaid.style.cssText = 'padding:5px 8px;color:#222'
strip.append(restsSaid)
let rests = 0
let lastDown = 0
let lost = 0
let lostRun = 0
let touching = false
let hovered
const hovers = (event, name) => {
  if (event.pointerType !== 'pen') return
  if (name === 'down') {
    touching = true
    lostRun = 0
    if (lastDown > 0 && event.timeStamp - lastDown >= 700) {
      rests += 1
      restsSaid.textContent = `rests ${rests}`
    }
    lastDown = event.timeStamp
  }
  if (name === 'up' || name === 'cancel') touching = false
  const hover = !touching && name === 'move' && event.pressure === 0 && event.buttons === 0
  if (hover && hovered) {
    const gap = event.timeStamp - hovered.timeStamp
    const moved = Math.hypot(event.clientX - hovered.clientX, event.clientY - hovered.clientY)
    if (gap >= 90 && gap <= 600 && moved < 100 && moved >= 2) {
      lost += 1
      lostRun += 1
      const frozen = lostRun >= 3
      if (frozen) lines.push({ k: 'other', t: round(now()), n: `freeze shown, run ${lostRun}`, on: '' })
      lostSaid.textContent = `lost ${lost}`
      lostSaid.style.background = frozen ? '#c62828' : 'transparent'
      lostSaid.style.color = frozen ? '#fff' : '#c62828'
    }
  }
  hovered = hover ? event : undefined
}
const shows = () => document.body.append(strip)
if (document.body) shows()
else add.call(document, 'DOMContentLoaded', shows)

// The pen's events, as the probe page records them.
const names = { pointerdown: 'down', pointermove: 'move', pointerup: 'up', pointercancel: 'cancel', gotpointercapture: 'got', lostpointercapture: 'lost' }
for (const [kind, name] of Object.entries(names)) {
  add.call(
    window,
    kind,
    (event) => {
      const line = { k: 'ev', t: round(now()), ts: round(event.timeStamp), n: name, id: event.pointerId, pt: event.pointerType, x: round(event.clientX), y: round(event.clientY), p: round(event.pressure), b: event.buttons }
      if (name === 'down' || name === 'move') line.on = event.target?.closest?.('.scribble__surface') ? 'page' : `other:${event.target?.tagName ?? ''}.${String(event.target?.className?.baseVal ?? event.target?.className ?? '').slice(0, 30)}`
      lines.push(line)
      hovers(event, name)
    },
    { capture: true, passive: true },
  )
}

// The touch events, with the pencil named, and what else Safari may do
// with a touch: a gesture, a menu, a selection, a focus, a click.
const told = (node) => `${node?.tagName ?? node?.nodeName ?? ''}.${String(node?.className?.baseVal ?? node?.className ?? '').slice(0, 30)}`
for (const [kind, name] of Object.entries({ touchstart: 'start', touchend: 'end', touchcancel: 'cancel' })) {
  add.call(window, kind, (event) =>
    lines.push({ k: 'touch', t: round(now()), ts: round(event.timeStamp), n: name, types: Array.from(event.changedTouches, (touch) => touch.touchType ?? 'direct'), open: event.touches.length, on: told(event.target) }),
    { capture: true, passive: true })
}
for (const kind of ['gesturestart', 'gestureend', 'contextmenu', 'selectstart', 'focusin', 'focusout', 'click', 'dblclick', 'scroll', 'resize'])
  add.call(window, kind, (event) => lines.push({ k: 'other', t: round(now()), n: kind, on: told(event.target) }), { capture: true, passive: true })
add.call(document, 'visibilitychange', () => lines.push({ k: 'other', t: round(now()), n: `visibility ${document.visibilityState}`, on: '' }))

// Each change of the page's elements, as one line for each batch.
const starts = () => {
  new MutationObserver((records) => {
    const what = new Map()
    for (const record of records) {
      const key = `${record.type}${record.attributeName ? ` ${record.attributeName}` : ''} ${told(record.target)}${record.addedNodes.length ? ` +${record.addedNodes.length}` : ''}${record.removedNodes.length ? ` -${record.removedNodes.length}` : ''}`
      what.set(key, (what.get(key) ?? 0) + 1)
    }
    lines.push({ k: 'dom', t: round(now()), n: records.length, what: [...what].slice(0, 12).map(([key, count]) => (count > 1 ? `${key} ×${count}` : key)) })
  }).observe(document.documentElement, { subtree: true, childList: true, attributes: true, characterData: true })
}
if (document.body) starts()
else add.call(document, 'DOMContentLoaded', starts)

let last = now()
const raf = window.requestAnimationFrame
// The frames' own loop is not timed.
const plain = Object.getPrototypeOf(window).requestAnimationFrame ?? raf
plain.call(window, function loop(time) {
  if (time - last > 50) lines.push({ k: 'frame', t: round(time), gap: round(time - last) })
  last = time
  plain.call(window, loop)
})

const meta = { mode: 'watch', label: 'proc', version, session, slow, test, x: [...flags], ua: navigator.userAgent, page: location.href }
const sends = () => {
  if (lines.length === 0) return
  const body = JSON.stringify({ meta, lines: lines.splice(0) })
  fetch(new URL('__watch', document.baseURI), { method: 'POST', keepalive: body.length < 60000, body }).catch(() => {})
}
const interval = Object.getPrototypeOf(window).setInterval ?? window.setInterval
interval.call(window, sends, 5000)
add.call(document, 'visibilitychange', () => document.visibilityState === 'hidden' && sends())
