// Two shader effects to try the pen's effects in the playground: `?effect=check`
// and `?effect=write`. lea keeps its own: these are the reference.

/** While the teacher checks: level lines of the distance to the ink move
 * outward around every stroke, bent by noise, with a glow, and a light
 * reads each stroke in its turn. */
let check = (~start): array<Effect.pass> => [
  Ribbon({
    grow: 34.,
    start,
    fragment: `
const vec3 violet = vec3(0.36, 0.27, 0.86);
const vec3 teal = vec3(0.02, 0.55, 0.55);

vec4 fragment(Ink k) {
  float age = u_time - u_start;
  vec2 screen = screenOf(k.at);
  float warp = 6.0 * fbm(screen * 0.025 + vec2(0.0, u_time * 0.15));
  float phase = (k.dist + warp) / 7.0 - age * 0.9;
  float line = smoothstep(0.1, 0.03, abs(fract(phase) - 0.5));
  float reach = 1.0 - smoothstep(u_grow * 0.35, u_grow, k.dist);
  float rise = smoothstep(0.0, 1.5, age);
  vec3 hue = mix(violet, teal, 0.5 + 0.5 * sin(k.along * 0.02 - u_time * 1.3 + k.seed));
  // A soft glow near the ink.
  float glow = exp(-k.dist / 9.0) * 0.18;
  // The reading light runs along each stroke in its turn.
  float head = mod(age * 260.0 - k.seed * 70.0, 1400.0) - 60.0;
  float light = exp(-pow((k.along - head) / 40.0, 2.0)) * (1.0 - smoothstep(0.0, 16.0, k.dist));
  return vec4(hue, (line * 0.5 + glow + light * 0.35) * reach * rise);
}`,
  }),
  Ink,
  Ribbon({
    start,
    fragment: `
vec4 fragment(Ink k) {
  float age = u_time - u_start;
  float head = mod(age * 260.0 - k.seed * 70.0, 1400.0) - 60.0;
  float light = exp(-pow((k.along - head) / 40.0, 2.0));
  return vec4(0.36, 0.27, 0.86, light * 0.8 * smoothstep(0.0, 1.5, age));
}`,
  }),
]

/** While the pen writes: the fresh ink burns, and sparks fly from the tip,
 * then fall. Each particle is thrown again every second, at its own phase,
 * from the point the pen wrote then. */
let write: array<Effect.pass> = [
  Ink,
  Ribbon({
    fragment: `
vec4 fragment(Ink k) {
  float since = u_time - k.born;
  return vec4(1.0, 0.5, 0.08, exp(-since * 2.5));
}`,
  }),
  Particles({
    count: 2400,
    vertex: `
Spark spark(int id) {
  if (u_pointCount == 0) return none(id);
  float f = float(id);
  float phase = hash(vec2(f, 1.7));
  float thrown = floor(u_time - phase) + phase;
  float t = u_time - thrown;
  vec4 p = pointAt(thrown);
  float life = 0.35 + 0.6 * hash(vec2(f, 3.1));
  // No spark while the pen does not write.
  if (thrown < p.z || thrown - p.z > 0.04 || t > life) return none(id);
  // Thrown up and sideways, then gravity, in pad units.
  vec2 v = vec2(hash(vec2(f, 5.0)) - 0.5, -hash(vec2(f, 7.0))) * vec2(320.0, 280.0);
  vec2 g = vec2(0.0, 900.0);
  vec2 at = p.xy + v * t + 0.5 * g * t * t;
  float left = 1.0 - t / life;
  vec3 hot = mix(vec3(0.85, 0.12, 0.02), vec3(1.0, 0.62, 0.1), left);
  return Spark(at, 1.0 + 1.6 * left, left, vec4(hot, 0.4 + 0.6 * left), f);
}`,
  }),
]
