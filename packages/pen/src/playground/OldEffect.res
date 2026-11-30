// Effect as committed at 9f0c557, before the culling and the curves
// on the GPU: the dev page's old painter draws with it, to compare.

// Shader effects on the ink, as the Pen page's proposal says. An effect is a
// list of passes, drawn in order over the pad. `Ink` is the pen's own
// drawing. A ribbon pass draws the lines again, grown or not, with a hook in
// the vertex stage and one in the fragment stage. A particles pass draws
// instanced quads, and its vertex hook moves each particle as a function of
// its number and the time: nothing runs on the CPU. A screen pass reads all
// that the passes before it drew, as a texture, and draws the whole pad
// again. The host writes the hooks in GLSL.
//
// Places are in pad units. Widths, distances out of the ink, sizes and
// `grow` are in CSS pixels. Times are in seconds on the clock of
// `performance.now()`, the clock of the pointer's time stamps.

type blend = Effect.blend = Over | Add | Multiply | Screen

/** `grow` widens the ribbon on each side, in CSS pixels, for the room
 * around the ink. `start` is the time the pass started: the shader reads it
 * as `u_start`. */
type ribbon = Effect.ribbon = {grow?: float, vertex?: string, fragment?: string, blend?: blend, start?: float}

type particles = Effect.particles = {count: int, vertex: string, fragment?: string, blend?: blend, start?: float}

type screen = Effect.screen = {fragment: string, start?: float}

type pass = Effect.pass = Ink | Ribbon(ribbon) | Particles(particles) | Screen(screen)

/** The passes draw on every animation frame unless all of them are the
 * pen's own ink. */
let animates = (passes: array<pass>) => passes->Array.some(pass => pass != Ink)

/** The ribbon's attributes, at these places for every program. */
let attributes = [
  "a_center",
  "a_dir",
  "a_side",
  "a_half",
  "a_depth",
  "a_color",
  "a_along",
  "a_born",
  "a_seed",
  "a_normal",
]

/** What every stage reads: the clock, the view, the written points and the
 * strokes, the host's numbers, and some noise. */
let common = `
uniform float u_time;
uniform float u_start;
uniform vec2 u_origin;
uniform float u_zoom;
uniform float u_ratio;
uniform vec2 u_size;
uniform vec2 u_offset;
uniform float u_grow;
uniform vec3 u_pointer;
uniform float u_dark;
// Four numbers of the host's, for its own use, such as a height or a speed.
// They are 0 until the host sets them.
uniform vec4 u_host;
uniform int u_pointCount;
uniform int u_strokeCount;
uniform highp sampler2D u_points;
uniform highp sampler2D u_strokes;

// A point the pen wrote on this page: x, y, the time it was written, and
// its stroke's number. The points are in the order they were written.
vec4 point(int i) {
  return texelFetch(u_points, ivec2(i % 1024, i / 1024), 0);
}

// The last point written at or before the time t.
vec4 pointAt(float t) {
  int low = 0;
  int high = u_pointCount - 1;
  for (int step = 0; step < 24; step++) {
    if (low >= high) break;
    int middle = (low + high + 1) / 2;
    if (point(middle).z <= t) low = middle; else high = middle - 1;
  }
  return point(low);
}

// A stroke: its length, the times of its first and last points, and 0.
vec4 stroke(float seed) {
  int i = int(seed + 0.5);
  return texelFetch(u_strokes, ivec2(i % 1024, i / 1024), 0);
}

// A point of the pad on the screen, in CSS pixels from the pad's corner.
vec2 screenOf(vec2 at) {
  return (at - u_origin) * u_zoom;
}

float hash(vec2 p) {
  p = fract(p * vec2(123.34, 456.21));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
}

float noise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  f = f * f * (3.0 - 2.0 * f);
  return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
             mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
  float sum = 0.0;
  float amp = 0.5;
  for (int i = 0; i < 4; i++) {
    sum += amp * noise(p);
    p *= 2.03;
    amp *= 0.5;
  }
  return sum;
}

// A fragment of a ribbon, or a vertex: where it lies on its stroke.
struct Ink {
  vec2 center;
  vec2 normal;
  vec2 at;
  float along;
  float total;
  float across;
  float dist;
  float width;
  float seed;
  float born;
  vec4 color;
};

struct Spark {
  vec2 at;
  float size;
  float life;
  vec4 color;
  float id;
};

// A particle that does not show.
Spark none(int id) {
  return Spark(vec2(0.0), 0.0, 0.0, vec4(0.0), float(id));
}
`

let vertexHead = `#version 300 es
precision highp float;
precision highp int;
${common}
`

let fragmentHead = `#version 300 es
precision highp float;
precision highp int;
${common}
out vec4 color;
`

let varyings = [
  ("vec2", "center"),
  ("vec2", "normal"),
  ("vec2", "at"),
  ("float", "along"),
  ("float", "total"),
  ("float", "side"),
  ("float", "width"),
  ("float", "seed"),
  ("float", "born"),
  ("vec4", "color"),
]

let declares = way => varyings->Array.map(((kind, name)) => `${way} ${kind} v_${name};`)->Array.join("\n")

let ribbonVertex = (hook: option<string>) =>
  `${vertexHead}
in vec2 a_center;
in vec2 a_dir;
in float a_side;
in float a_half;
in float a_depth;
in vec4 a_color;
in float a_along;
in float a_born;
in float a_seed;
in vec2 a_normal;
${declares("out")}
${hook->Option.getOr("void vertex(inout Ink k) {}")}
void main() {
  vec2 center = a_center + u_offset;
  vec2 at = center + a_dir * abs(a_side) * (a_half + u_grow / u_zoom);
  Ink k = Ink(center, a_normal, at, a_along, stroke(a_seed).x, a_side, 0.0, a_half * u_zoom, a_seed, a_born, a_color);
  vertex(k);
  vec2 clip = (k.at - u_origin) * u_zoom * u_ratio / u_size * 2.0 - 1.0;
  gl_Position = vec4(clip.x, -clip.y, a_depth * 2.0 - 1.0, 1.0);
  v_center = k.center;
  v_normal = k.normal;
  v_at = k.at;
  v_along = k.along;
  v_total = k.total;
  v_side = k.across;
  v_width = k.width;
  v_seed = k.seed;
  v_born = k.born;
  v_color = k.color;
}`

let ribbonFragment = (hook: option<string>) =>
  `${fragmentHead}
${declares("in")}
${hook->Option.getOr("vec4 fragment(Ink k) { return k.color; }")}
void main() {
  float r = abs(v_side) * (v_width + u_grow);
  Ink k = Ink(v_center, v_normal, v_at, v_along, v_total, v_side, max(r - v_width, 0.0), v_width, v_seed, v_born, v_color);
  vec4 c = fragment(k);
  c.a = clamp(c.a, 0.0, 1.0);
  color = vec4(c.rgb * c.a, c.a);
}`

let particlesVertex = (hook: string) =>
  `${vertexHead}
out vec2 v_uv;
out vec2 v_at;
out float v_size;
out float v_life;
out vec4 v_color;
out float v_id;
${hook}
void main() {
  Spark s = spark(gl_InstanceID);
  vec2 corner = vec2(float(gl_VertexID & 1), float(gl_VertexID >> 1)) * 2.0 - 1.0;
  vec2 px = (s.at - u_origin) * u_zoom * u_ratio + corner * s.size * u_ratio;
  vec2 clip = px / u_size * 2.0 - 1.0;
  gl_Position = s.life > 0.0 ? vec4(clip.x, -clip.y, 0.0, 1.0) : vec4(2.0, 2.0, 2.0, 1.0);
  v_uv = corner;
  v_at = s.at;
  v_size = s.size;
  v_life = s.life;
  v_color = s.color;
  v_id = s.id;
}`

let particlesFragment = (hook: option<string>) =>
  `${fragmentHead}
in vec2 v_uv;
in vec2 v_at;
in float v_size;
in float v_life;
in vec4 v_color;
in float v_id;
${hook->Option.getOr(
      "vec4 fragment(Spark s, vec2 uv) { return vec4(s.color.rgb, s.color.a * smoothstep(1.0, 0.0, length(uv))); }",
    )}
void main() {
  vec4 c = fragment(Spark(v_at, v_size, v_life, v_color, v_id), v_uv);
  c.a = clamp(c.a, 0.0, 1.0);
  color = vec4(c.rgb * c.a, c.a);
}`

let screenVertex = `${vertexHead}
out vec2 v_at;
void main() {
  vec2 clip = vec2(float((gl_VertexID & 1) * 4 - 1), float((gl_VertexID >> 1) * 4 - 1));
  gl_Position = vec4(clip, 0.0, 1.0);
  v_at = u_origin + vec2(clip.x + 1.0, 1.0 - clip.y) * 0.5 * u_size / (u_ratio * u_zoom);
}`

/** The screen hook reads `below`, premultiplied, and returns a
 * premultiplied color. */
let screenFragment = (hook: string) =>
  `${fragmentHead}
uniform sampler2D u_below;
in vec2 v_at;
vec4 below(vec2 at) {
  vec2 uv = (at - u_origin) * u_zoom * u_ratio / u_size;
  return texture(u_below, vec2(uv.x, 1.0 - uv.y));
}
${hook}
void main() {
  color = fragment(v_at);
}`

/** The vertex and fragment sources of a pass: none for the pen's ink. */
let sources = (pass: pass) =>
  switch pass {
  | Ink => None
  | Ribbon(ribbon) => Some((ribbonVertex(ribbon.vertex), ribbonFragment(ribbon.fragment)))
  | Particles(particles) => Some((particlesVertex(particles.vertex), particlesFragment(particles.fragment)))
  | Screen(screen) => Some((screenVertex, screenFragment(screen.fragment)))
  }
