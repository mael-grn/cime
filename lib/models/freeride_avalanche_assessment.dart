// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:cime/models/bera_bulletin.dart';

/// Évaluation synthétique du risque d'avalanche le long d'une piste freeride,
/// croisant le MNT (altitude, pente, exposition) et le BERA Météo-France.
final class FreerideAvalancheAssessment {
  const FreerideAvalancheAssessment({
    required this.bera,
    required this.maxRiskLevel,
    required this.exposedRatio,
    required this.maxSlopeDeg,
    required this.avgSlopeDeg,
    required this.minElevationM,
    required this.maxElevationM,
    required this.dominantAspect,
    required this.aspects,
    required this.matchingDangerousAspects,
    required this.beraRiskMin,
    required this.beraRiskMax,
    required this.sampleCount,
  });

  /// Bulletin BERA du massif associé (peut être `null` hors zone couverte / hors-ligne sans cache).
  final BeraBulletin? bera;

  /// Niveau de risque maximal rencontré le long de la piste :
  /// `-1` indisponible, `0` faible, `1` modéré, `2` marqué, `3` fort, `4` extrême.
  final int maxRiskLevel;

  /// Proportion (`0.0..1.0`) des points échantillonnés présentant un risque >= 1.
  final double exposedRatio;

  /// Pente maximale rencontrée sur le tracé (en degrés).
  final double maxSlopeDeg;

  /// Pente moyenne sur le tracé (en degrés).
  final double avgSlopeDeg;

  /// Altitude minimale échantillonnée sur le tracé (m).
  final double minElevationM;

  /// Altitude maximale échantillonnée sur le tracé (m).
  final double maxElevationM;

  /// Exposition dominante (moyenne circulaire des orientations, ex. `'NO'`).
  final String dominantAspect;

  /// Orientations traversées par la piste, triées par prépondérance (ex. `['NO', 'N']`).
  final List<String> aspects;

  /// Orientations de la piste figurant dans les pentes dangereuses du BERA.
  final List<String> matchingDangerousAspects;

  /// Indice BERA minimal applicable sur la tranche d'altitude de la piste (0 si indisponible).
  final int beraRiskMin;

  /// Indice BERA maximal applicable sur la tranche d'altitude de la piste (0 si indisponible).
  final int beraRiskMax;

  /// Nombre de points MNT valides analysés le long de la piste.
  final int sampleCount;

  bool get hasBera {
    final bulletin = bera;
    return bulletin != null && bulletin.riskMax > 0;
  }

  bool get hasDangerousAspectMatch => matchingDangerousAspects.isNotEmpty;
}
