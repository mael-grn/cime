// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:typed_data';
import 'package:cime/models/bera_bulletin.dart';
import 'package:cime/utils/dem_terrain_utils.dart';
import 'package:cime/utils/terrarium_png_decoder.dart';

/// Paramètres sérialisables pour le rendu d'une tuile de risque d'avalanche en Isolate.
final class RiskTileRenderInput {
  const RiskTileRenderInput({
    required this.pngBytes,
    required this.z,
    required this.y,
    required this.bera,
    this.gridSize = DemTerrainUtils.fastRenderSize,
  });

  final Uint8List pngBytes;
  final int z;
  final int y;
  final BeraBulletin bera;
  final int gridSize;
}

/// Calcul pur du niveau de risque d'avalanche par pixel à partir du BERA,
/// de la pente (°) et de l'exposition du versant (°).
abstract final class AvalancheRiskUtils {
  static const List<String> _frDirs = <String>[
    'N',
    'NE',
    'E',
    'SE',
    'S',
    'SO',
    'O',
    'NO',
  ];

  /// Construit un masque 8 bits des orientations dangereuses du BERA pour un lookup O(1).
  static int dangerousAspectMask(List<String> dangerousAspects) {
    var mask = 0;
    for (final dir in dangerousAspects) {
      final idx = _frDirs.indexOf(dir);
      if (idx >= 0) {
        mask |= 1 << idx;
      }
    }
    return mask;
  }

  /// Retourne le niveau de risque (0 = aucun, 1 = jaune, 2 = orange, 3 = rouge, 4 = violet).
  static int riskLevel({
    required int beraRisk,
    required double slopeDeg,
    required double aspectDeg,
    required int dangerousMask,
  }) {
    if (beraRisk <= 0 || slopeDeg < 28.0) return 0;

    final double base = switch (beraRisk) {
      1 => 0.5,
      2 => 1.5,
      3 => 2.5,
      4 => 3.5,
      _ => 4.5,
    };

    final double slopeMod;
    if (slopeDeg < 30.0) {
      slopeMod = -1.0;
    } else if (slopeDeg < 35.0) {
      slopeMod = 0.0;
    } else if (slopeDeg < 40.0) {
      slopeMod = 0.75;
    } else if (slopeDeg <= 50.0) {
      slopeMod = 1.25;
    } else {
      slopeMod = 0.75;
    }

    double aspectMod = 0.0;
    if (dangerousMask != 0) {
      final dirIdx = (((aspectDeg % 360.0 + 360.0) % 360.0) + 22.5) ~/ 45 % 8;
      final isDangerous = (dangerousMask & (1 << dirIdx)) != 0;
      aspectMod = isDangerous ? 0.75 : -0.5;
    }

    final score = base + slopeMod + aspectMod;
    if (score < 1.5) return 0;
    if (score < 2.5) return 1; // Jaune
    if (score < 3.5) return 2; // Orange
    if (score < 4.5) return 3; // Rouge
    return 4; // Violet
  }

  /// Génère une tuile RGBA8888 des zones à risque depuis les octets PNG Terrarium.
  static Uint8List renderRiskTileFromTerrariumPng(RiskTileRenderInput input) {
    final size = input.gridSize;
    final rgba = Uint8List(size * size * 4);
    final bera = input.bera;
    if (bera.riskMax <= 0) return rgba;

    final grid = TerrariumPngDecoder.decodeToElevationGrid(
      input.pngBytes,
      targetSize: size,
    );
    if (grid == null) return rgba;

    final cellSizeM = DemTerrainUtils.metersPerPixelAtTile(
      input.z,
      input.y,
      gridSize: size,
    );
    final mask = dangerousAspectMask(bera.dangerousAspects);

    for (var py = 0; py < size; py++) {
      for (var px = 0; px < size; px++) {
        final terrain = DemTerrainUtils.sampleTerrain(
          grid: grid,
          px: px,
          py: py,
          cellSizeM: cellSizeM,
          gridSize: size,
        );
        if (terrain == null) continue;

        final level = riskLevel(
          beraRisk: bera.riskForElevation(terrain.elevationM),
          slopeDeg: terrain.slopeDeg,
          aspectDeg: terrain.aspectDeg,
          dangerousMask: mask,
        );
        if (level == 0) continue;

        final outIdx = (py * size + px) * 4;
        switch (level) {
          case 1: // Jaune (#FACC15)
            rgba[outIdx] = 0xFA;
            rgba[outIdx + 1] = 0xCC;
            rgba[outIdx + 2] = 0x15;
            rgba[outIdx + 3] = 0xB8;
          case 2: // Orange (#F97316)
            rgba[outIdx] = 0xF9;
            rgba[outIdx + 1] = 0x73;
            rgba[outIdx + 2] = 0x16;
            rgba[outIdx + 3] = 0xC4;
          case 3: // Rouge (#EF4444)
            rgba[outIdx] = 0xEF;
            rgba[outIdx + 1] = 0x44;
            rgba[outIdx + 2] = 0x44;
            rgba[outIdx + 3] = 0xD0;
          default: // Violet (#A855F7)
            rgba[outIdx] = 0xA8;
            rgba[outIdx + 1] = 0x55;
            rgba[outIdx + 2] = 0xF7;
            rgba[outIdx + 3] = 0xDC;
        }
      }
    }

    return rgba;
  }
}
