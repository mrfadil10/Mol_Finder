#version 460 core

// Draws one cell of the sprite atlas used by the molecule renderer:
//   mode 0: a lit sphere in uColor, ray-cast per pixel (sphere impostor),
//   mode 1: a white cylinder seen side-on (shading across its width), which
//           the renderer tints per bond with vertex colors,
//   mode 2: plain white, for ribbon triangles lit per vertex on the CPU.
// Every cell keeps a transparent margin so mipmapped sampling never mixes
// neighboring cells.
// Output is premultiplied alpha.

#include <flutter/runtime_effect.glsl>

uniform vec2 uOrigin;   // top-left of the cell, in pixels
uniform float uSize;    // cell width and height, in pixels
uniform float uMargin;  // transparent border, in pixels
uniform vec4 uColor;    // sphere color (straight alpha)
uniform float uMode;

out vec4 fragColor;

// Toward the light, in screen space with y down and z toward the viewer:
// upper-left, in front.
const vec3 kLight = vec3(-0.40, -0.55, 0.73);

void main() {
  vec2 local = FlutterFragCoord().xy - uOrigin;
  float radiusPx = uSize * 0.5 - uMargin;
  vec2 p = (local - vec2(uSize * 0.5)) / radiusPx; // -1..1 inside the shape
  float pixel = 1.0 / radiusPx;
  vec3 light = normalize(kLight);

  if (uMode < 0.5) {
    float r = length(p);
    float alpha = 1.0 - smoothstep(1.0 - 1.5 * pixel, 1.0, r);
    if (alpha <= 0.0) {
      fragColor = vec4(0.0);
      return;
    }
    vec3 n = vec3(p, sqrt(max(0.0, 1.0 - r * r)));
    float diffuse = max(dot(n, light), 0.0);
    vec3 h = normalize(light + vec3(0.0, 0.0, 1.0));
    float specular = pow(max(dot(n, h), 0.0), 48.0);
    // Darken the silhouette a little, a cheap stand-in for occlusion.
    float rim = mix(1.0, 0.55, smoothstep(0.55, 1.0, r));
    vec3 color = uColor.rgb * (0.30 + 0.70 * diffuse) * rim + 0.45 * specular;
    fragColor = vec4(clamp(color, 0.0, 1.0) * alpha, alpha);
  } else if (uMode < 1.5) {
    // Transparent margin on every side, so smaller mip levels never bleed
    // this opaque band into neighboring cells.
    float y = p.y;
    float alpha = (1.0 - smoothstep(1.0 - 1.5 * pixel, 1.0, abs(y))) *
        step(uMargin, local.x) * step(local.x, uSize - uMargin);
    vec3 n = vec3(0.0, y, sqrt(max(0.0, 1.0 - y * y)));
    float diffuse = max(dot(n, light), 0.0);
    vec3 h = normalize(light + vec3(0.0, 0.0, 1.0));
    float specular = pow(max(dot(n, h), 0.0), 32.0);
    float shade = clamp(0.35 + 0.65 * diffuse + 0.30 * specular, 0.0, 1.0);
    fragColor = vec4(vec3(shade) * alpha, alpha);
  } else {
    vec2 inside = step(vec2(uMargin), local) * step(local, vec2(uSize - uMargin));
    fragColor = vec4(inside.x * inside.y);
  }
}
