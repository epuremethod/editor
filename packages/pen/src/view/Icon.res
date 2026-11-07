// lea's Egyptian signs, copied from lea/icons.

@module("./icons/settings.svg?raw") external settings: string = "default"
@module("./icons/delete.svg?raw") external delete: string = "default"

@react.component
let make = (~svg: string, ~className: string="") =>
  <span className={`icon ${className}`} ariaHidden=true dangerouslySetInnerHTML={{"__html": svg}} />

/** The recorder's signs: a thin plus to start, a square to stop. */
let record = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round"><path d="M12 5V19M5 12H19"/></svg>`
let stop = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="currentColor"><rect x="6" y="6" width="12" height="12"/></svg>`
