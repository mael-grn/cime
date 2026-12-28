#version 460 core

// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform vec2 uOffset;
uniform float uTime;
uniform vec3 uColorBase;
uniform vec3 uColorMid;
uniform vec3 uColorAccent;
uniform float uGrainStrength;

out vec4 fragColor;

float hash12(vec2 p) {
  vec3 p3 = fract(vec3(p.xyx) * 0.1031);
  p3 += dot(p3, p3.yzx + 33.33);
  return fract((p3.x + p3.y) * p3.z);
}

float valueNoise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  vec2 u = f * f * (3.0 - 2.0 * f);

  float a = hash12(i);
  float b = hash12(i + vec2(1.0, 0.0));
  float c = hash12(i + vec2(0.0, 1.0));
  float d = hash12(i + vec2(1.0, 1.0));

  return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
  float value = 0.0;
  float amp = 0.52;
  mat2 rot = mat2(0.80, 0.60, -0.60, 0.80);
  for (int i = 0; i < 3; i++) {
    value += amp * valueNoise(p);
    p = rot * p * 2.02 + vec2(17.1, 31.7);
    amp *= 0.48;
  }
  return value;
}

void main() {
  vec2 fragCoord = FlutterFragCoord().xy;
  float minDim = max(min(uSize.x, uSize.y), 1.0);
  vec2 uv = (fragCoord / minDim) + uOffset;

  // Axe diagonal doux pour une propagation fluide typée Material 3 Expressive.
  mat2 tilt = mat2(0.88, -0.47, 0.47, 0.88);
  vec2 p = tilt * uv;

  // Propagation continue des vagues vers l'avant (uTime en radians continus).
  float flow = uTime;
  float n1 = fbm(p * 1.40 - vec2(flow * 0.14, flow * 0.24));
  float n2 = fbm(p * 2.25 + vec2(n1 * 1.15 - flow * 0.10, n1 * 0.90 - flow * 0.20));

  // Onde principale qui se propage nettement pour illustrer le chargement.
  float waveA = sin(p.y * 5.8 - flow * 1.0 + n1 * 3.4);
  float waveB = sin(p.y * 9.4 + p.x * 1.3 - flow * 1.5 + n2 * 2.8);
  float bandMid = smoothstep(-0.55, 0.60, waveA * 0.66 + waveB * 0.34);

  // Front d'onde secondaire plus lumineux qui balaie doucement la surface.
  float pulse = sin(p.y * 3.6 - flow * 1.0 + n1 * 2.1);
  float ridgeWave = sin(p.y * 7.8 - p.x * 0.7 - flow * 1.0 + (n1 + n2) * 2.4);
  float bandAccent =
      smoothstep(0.12, 0.88, ridgeWave) * (0.45 + 0.55 * smoothstep(-0.4, 0.8, pulse));

  // Composition chromatique harmonisée avec la palette active.
  vec3 color = mix(uColorBase, uColorMid, bandMid * 0.88);
  color = mix(color, uColorAccent, bandAccent * 0.70);

  // Grain bruité fin façon verre dépoli / Material 3 Expressive (stable à l'écran).
  float grain = (hash12(floor(fragCoord)) - 0.5) * 2.0;
  float fineNoise = (valueNoise(fragCoord * 0.38) - 0.5) * 1.1;
  color += (grain * 0.65 + fineNoise * 0.35) * uGrainStrength;

  fragColor = vec4(clamp(color, 0.0, 1.0), 1.0);
}
