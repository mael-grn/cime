#version 460 core

// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uTime;
uniform vec2 uTargetPos;     // Position normalisée de la forme (ex. haut = (0, -0.34))
uniform float uTargetDir;    // Angle directionnel en radians (0 = vers le haut)
uniform float uZoneSize;     // Taille normalisée de la zone de neige [0.0 .. 1.0]
uniform float uTurbulence;   // Amplitude de morphing organique des lobes
uniform float uPresence;     // Intensité chromatique [0.35 .. 1.0]
uniform float uGrainStrength;
uniform vec3 uColorBase;
uniform vec3 uColorMid;
uniform vec3 uColorAccent;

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

// Forme organique Material 3 Expressive directionnelle :
// change de silhouette dans le temps (morphing harmonique) et s'allonge
// légèrement vers la direction de la zone de neige.
float directionalBlobField(
  vec2 p,
  vec2 center,
  float baseRadius,
  float dirAngle,
  float t,
  float lobeAmp,
  float softness
) {
  vec2 d = p - center;

  // Aligne l'axe -Y local sur la direction de la zone (dirAngle = 0 -> haut).
  float ca = cos(-dirAngle);
  float sa = sin(-dirAngle);
  d = mat2(ca, -sa, sa, ca) * d;

  // Léger étirement organique dans l'axe de la direction pour suggérer le cap.
  d.x *= 1.08;
  d.y *= 0.90;

  float dist = length(d);
  float theta = atan(d.y, d.x);

  // Morphing lent et expressif entre formes organiques (galet, trèfle, coussin).
  float w2 = 0.13 * sin(t * 0.62);
  float w3 = 0.11 * cos(t * 0.50 + 1.3) * lobeAmp;
  float w4 = 0.09 * sin(t * 0.41 + 2.6) * lobeAmp;
  // Douce proue orientée vers -Y (theta = -pi/2) pour indiquer la direction.
  float prow = 0.08 * sin(-theta);

  float rMod = 1.0
      + prow
      + w2 * cos(2.0 * theta + t * 0.42)
      + w3 * cos(3.0 * theta - t * 0.36)
      + w4 * cos(4.0 * theta + t * 0.28);

  float targetR = baseRadius * rMod;
  return 1.0 - smoothstep(targetR * (1.0 - softness), targetR * (1.0 + softness), dist);
}

void main() {
  vec2 fragCoord = FlutterFragCoord().xy;
  vec2 screenCenter = uSize * 0.5;
  float minDim = max(min(uSize.x, uSize.y), 1.0);
  vec2 uv = (fragCoord - screenCenter) / minDim;

  float t = uTime;
  float lobeAmp = clamp(uTurbulence, 0.5, 1.7);

  // Taille de la forme directement pilotée par l'étendue réelle de la zone de neige.
  float mainRadius = mix(0.28, 0.72, clamp(uZoneSize, 0.0, 1.0));

  // Légère respiration organique autour de la position cible (en haut si changement < 5 km,
  // ou sur le bord correspondant à la direction de la zone la plus proche).
  vec2 breath = vec2(
    0.035 * sin(t * 0.55),
    0.030 * cos(t * 0.47)
  );
  vec2 mainCenter = uTargetPos + breath;

  float mainBlob = directionalBlobField(
    uv,
    mainCenter,
    mainRadius,
    uTargetDir,
    t,
    lobeAmp,
    0.46
  );

  // Forme satellite qui accompagne et fusionne doucement avec la forme principale
  // pour donner du relief M3 Expressive et amplifier la sensation de taille.
  vec2 dirVec = vec2(sin(uTargetDir), -cos(uTargetDir));
  vec2 perpVec = vec2(-dirVec.y, dirVec.x);
  vec2 satCenter = mainCenter
      + perpVec * (0.16 * sin(t * 0.44 + 0.8) * (0.6 + 0.6 * uZoneSize))
      - dirVec * (0.10 + 0.06 * cos(t * 0.39));

  float satBlob = directionalBlobField(
    uv,
    satCenter,
    mainRadius * 0.76,
    uTargetDir + 0.35 * sin(t * 0.32),
    t * 1.10 + 1.9,
    lobeAmp * 1.1,
    0.54
  );

  float midField = clamp(mainBlob * 0.90 + satBlob * 0.62, 0.0, 1.0);
  float accentField = clamp(satBlob * 0.82 + (mainBlob * satBlob) * 0.65, 0.0, 1.0);

  vec3 color = mix(uColorBase, uColorMid, midField * uPresence);
  color = mix(color, uColorAccent, accentField * uPresence * 0.92);

  // Grain bruité fin et tactile (stable à l'écran).
  float grain = (hash12(floor(fragCoord)) - 0.5) * 2.0;
  float fineNoise = (valueNoise(fragCoord * 0.42) - 0.5) * 1.0;
  color += (grain * 0.68 + fineNoise * 0.32) * uGrainStrength;

  fragColor = vec4(clamp(color, 0.0, 1.0), 1.0);
}
