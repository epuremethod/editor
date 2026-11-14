// The few WebGL2 calls the painter needs, typed.

type t
type shader
type program
type buffer
type vao
type location

/** A WebGL2 context, or none where the browser has no WebGL2. */
let context: (Dom.element, {..}) => option<t> = %raw(`(canvas, options) => canvas.getContext("webgl2", options) ?? undefined`)

@send external createShader: (t, int) => shader = "createShader"
@send external shaderSource: (t, shader, string) => unit = "shaderSource"
@send external compileShader: (t, shader) => unit = "compileShader"
@send external shaderOk: (t, shader, @as(35713) _) => bool = "getShaderParameter"
@send external shaderLog: (t, shader) => string = "getShaderInfoLog"
@send external createProgram: t => program = "createProgram"
@send external attachShader: (t, program, shader) => unit = "attachShader"
@send external bindAttribLocation: (t, program, int, string) => unit = "bindAttribLocation"
@send external linkProgram: (t, program) => unit = "linkProgram"
@send external programOk: (t, program, @as(35714) _) => bool = "getProgramParameter"
@send external programLog: (t, program) => string = "getProgramInfoLog"
@send external useProgram: (t, program) => unit = "useProgram"
@send external uniformLocation: (t, program, string) => location = "getUniformLocation"
@send external uniform1f: (t, location, float) => unit = "uniform1f"
@send external uniform2f: (t, location, float, float) => unit = "uniform2f"

@send external createBuffer: t => buffer = "createBuffer"
@send external bindBuffer: (t, int, buffer) => unit = "bindBuffer"
@send external bufferSize: (t, int, int, int) => unit = "bufferData"
@send external bufferSubData: (t, int, int, 'data, int, int) => unit = "bufferSubData"
@send external createVertexArray: t => vao = "createVertexArray"
@send external bindVertexArray: (t, vao) => unit = "bindVertexArray"
@send external enableAttrib: (t, int) => unit = "enableVertexAttribArray"
@send
external attribPointer: (t, int, int, int, bool, int, int) => unit = "vertexAttribPointer"

@send external viewport: (t, int, int, int, int) => unit = "viewport"
@send external clearColor: (t, float, float, float, float) => unit = "clearColor"
@send external clearDepth: (t, float) => unit = "clearDepth"
@send external clear: (t, int) => unit = "clear"
@send external enable: (t, int) => unit = "enable"
@send external depthFunc: (t, int) => unit = "depthFunc"
@send external disable: (t, int) => unit = "disable"
@send external depthMask: (t, bool) => unit = "depthMask"
@send external colorMask: (t, bool, bool, bool, bool) => unit = "colorMask"
@send external clearStencil: (t, int) => unit = "clearStencil"
@send external stencilFunc: (t, int, int, int) => unit = "stencilFunc"
@send external stencilOp: (t, int, int, int) => unit = "stencilOp"
@send external blendFunc: (t, int, int) => unit = "blendFunc"
@send external drawElements: (t, int, int, int, int) => unit = "drawElements"
@send external isContextLost: t => bool = "isContextLost"
@send external sampleCount: (t, @as(32937) _) => int = "getParameter"

/** Gives the context's memory back at once, not when the page is
 * collected. */
let releases: t => unit = %raw(`gl => {
  const lose = gl.getExtension("WEBGL_lose_context")
  if (lose) lose.loseContext()
}`)

let arrayBuffer = 0x8892
let elementBuffer = 0x8893
let dynamicDraw = 0x88E8
let float = 0x1406
let unsignedByte = 0x1401
let unsignedInt = 0x1405
let triangles = 4
let depthTest = 0x0B71
let blend = 0x0BE2
let less = 0x0201
let colorBit = 0x4000
let depthBit = 0x0100
let stencilBit = 0x0400
let stencilTest = 0x0B90
let always = 0x0207
let notEqual = 0x0205
let keep = 0x1E00
let invert = 0x150A
let zero = 0
let one = 1
let oneMinusSrcAlpha = 0x0303
let vertexShader = 0x8B31
let fragmentShader = 0x8B30

/** A program from two sources, with the attributes at fixed places. */
let program = (gl: t, ~vertex, ~fragment, ~attributes: array<string>) => {
  let compiled = (kind, source) => {
    let shader = createShader(gl, kind)
    shaderSource(gl, shader, source)
    compileShader(gl, shader)
    if !shaderOk(gl, shader) {
      JsError.throwWithMessage(shaderLog(gl, shader))
    }
    shader
  }
  let made = createProgram(gl)
  attachShader(gl, made, compiled(vertexShader, vertex))
  attachShader(gl, made, compiled(fragmentShader, fragment))
  attributes->Array.forEachWithIndex((name, index) => bindAttribLocation(gl, made, index, name))
  linkProgram(gl, made)
  if !programOk(gl, made) {
    JsError.throwWithMessage(programLog(gl, made))
  }
  made
}
