#include <flutter/runtime_effect.glsl>
uniform vec2 u_size;
uniform float u_pressure;
uniform float u_radius;
uniform sampler2D u_input;
out vec4 frag_color;
void main() {
  vec2 uv = FlutterFragCoord().xy / u_size;
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;
#endif
  vec2 p = uv * u_size - u_size * 0.5;
  float radius = min(u_radius, min(u_size.x, u_size.y) * 0.5);
  vec2 q = abs(p) - u_size * 0.5 + vec2(radius);
  float distanceToEdge = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;
  float edge = 1.0 - smoothstep(0.0, 6.0, abs(distanceToEdge));
  vec2 normal = sign(p) * normalize(max(q, vec2(0.0)) + vec2(0.001));
  // Refraction is confined to the rounded rim. No moving veil over the centre.
  vec2 bend = normal * edge * (1.5 + u_pressure * 1.5) / u_size;
  vec2 sampleUv = clamp(uv - bend, vec2(0.001), vec2(0.999));
  frag_color = texture(u_input, sampleUv);
}
