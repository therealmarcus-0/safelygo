// "Liquid glass" lens for a glass panel (used as a BackdropFilter, Impeller only).
//
// It bends the picture behind the panel near the rounded edges, like looking
// through a thick piece of glass, with a faint color fringe and a bright rim.
// The middle of the panel is left alone so text stays easy to read.
//
// Flutter's rules for filter shaders: the FIRST uniform must be a vec2 (the
// engine fills it with the panel size) and there must be a sampler2D (the
// engine fills it with the picture behind the panel).
#version 460 core

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;      // set by the engine
uniform float uRadius;   // corner radius of the panel, in pixels (set from Dart)
uniform float uBevel;    // how wide the bent edge band is, in pixels (set from Dart)
uniform sampler2D uTex;  // the picture behind the panel (set by the engine)

out vec4 fragColor;

// Signed distance to a rounded rectangle centered on the origin:
// negative inside, positive outside.
float sdRoundRect(vec2 p, vec2 halfSize, float r) {
  vec2 q = abs(p) - halfSize + r;
  return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

vec4 sampleBackdrop(vec2 pixel) {
  vec2 uv = clamp(pixel / uSize, vec2(0.001), vec2(0.999));
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;  // OpenGL ES has the y axis upside down
#endif
  return texture(uTex, uv);
}

void main() {
  vec2 pixel = FlutterFragCoord().xy;
  vec2 halfSize = uSize * 0.5;
  vec2 p = pixel - halfSize;
  float r = min(uRadius, min(halfSize.x, halfSize.y));

  float d = sdRoundRect(p, halfSize, r);        // < 0 inside the panel

  // Which way is "outwards" at this point (slope of the distance).
  vec2 e = vec2(1.0, 0.0);
  vec2 n = normalize(vec2(
      sdRoundRect(p + e.xy, halfSize, r) - sdRoundRect(p - e.xy, halfSize, r),
      sdRoundRect(p + e.yx, halfSize, r) - sdRoundRect(p - e.yx, halfSize, r)) + 1e-5);

  // 0 deep inside, 1 right at the edge. Squared so the bend is strongest at the rim.
  float edge = 1.0 - clamp(-d / uBevel, 0.0, 1.0);
  float bend = edge * edge;

  // Pull the picture from further inside towards the edge (a magnifying rim),
  // a little more for blue than for red so the rim has a faint rainbow fringe.
  float strength = uBevel * 0.9 * bend;
  vec4 centre = sampleBackdrop(pixel - n * strength);
  float red = sampleBackdrop(pixel - n * strength * 0.94).r;
  float blue = sampleBackdrop(pixel - n * strength * 1.06).b;
  vec3 color = vec3(red, centre.g, blue);

  // Light catching the rim: brighter on the top-left, dimmer on the bottom-right.
  float facing = 0.5 + 0.5 * dot(n, normalize(vec2(-1.0, -1.0)));
  color += vec3(0.30) * bend * (0.25 + 0.75 * facing);

  fragColor = vec4(color, centre.a);
}
