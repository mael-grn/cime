// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:math' as math;
import 'package:cime/enums/snow_quality.dart';
import 'package:cime/models/bera_bulletin.dart';
import 'package:cime/models/snow_algorithm_config.dart';
import 'package:cime/models/snow_profile.dart';
import 'package:cime/models/snow_stratigraphy.dart';
import 'package:cime/models/snow_timeline_event.dart';
import 'package:cime/utils/dem_horizon_utils.dart';

/// Étape de l'arbre de décision de classification de la qualité de neige.
final class SnowDecisionStep {
  const SnowDecisionStep({
    required this.label,
    required this.conditionText,
    required this.matched,
  });

  final String label;
  final String conditionText;
  final bool matched;
}

/// Rapport exhaustif d'analyse V4 d'un point précis (terrain, bilan physique
/// saisonnier, variables de surface, indice de confiance, arbre de décision).
final class SnowAnalysisReport {
  const SnowAnalysisReport({
    required this.lat,
    required this.lng,
    required this.elevationM,
    required this.slopeDeg,
    required this.aspectDeg,
    required this.computedAtUtc,
    required this.seasonStartUtc,
    required this.weatherHoursCount,
    required this.finalProfile,
    required this.rawPhysicalDepthCm,
    required this.averageDensityKgM3,
    required this.surfaceDensityKgM3,
    this.skinLiquidMm = 0.0,
    this.subLiquidMm = 0.0,
    this.isSubsurfaceSupporting = false,
    required this.albedo,
    required this.coldContentMm,
    required this.windWorked,
    required this.leewardLoadBalance,
    this.facetIndex = 0.0,
    required this.crustStrengthMm,
    required this.hasRefrozenCrust,
    required this.meltFreezeCycles,
    required this.totalSnowfallSweMm,
    required this.totalRainMm,
    required this.totalThermalMeltMm,
    required this.totalSolarMeltMm,
    required this.totalRainMeltMm,
    required this.slopeHoldingFactor,
    required this.orographicFactor,
    required this.lastAirTempC,
    required this.lastPhaseTempC,
    required this.lastLongwaveCoolingC,
    required this.anchorCalibrationApplied,
    required this.anchorsUsedCount,
    this.nivoseAnchorsCount = 0,
    this.horizon,
    this.bera,
    this.stratigraphy = SnowStratigraphySummary.empty,
    this.timelineEvents = const <SnowTimelineEvent>[],
    this.isOfflinePack = false,
    required this.config,
  });

  final double lat;
  final double lng;
  final double elevationM;
  final double slopeDeg;
  final double aspectDeg;
  final DateTime computedAtUtc;
  final DateTime seasonStartUtc;
  final int weatherHoursCount;

  final SnowProfile finalProfile;
  final double rawPhysicalDepthCm;
  final double averageDensityKgM3;
  final double surfaceDensityKgM3;
  final double skinLiquidMm;
  final double subLiquidMm;
  final bool isSubsurfaceSupporting;
  final double albedo;
  final double coldContentMm;
  final double windWorked;
  final double leewardLoadBalance;
  final double facetIndex;
  final double crustStrengthMm;
  final bool hasRefrozenCrust;
  final int meltFreezeCycles;

  final double totalSnowfallSweMm;
  final double totalRainMm;
  final double totalThermalMeltMm;
  final double totalSolarMeltMm;
  final double totalRainMeltMm;
  final double slopeHoldingFactor;
  final double orographicFactor;
  final double lastAirTempC;
  final double lastPhaseTempC;
  final double lastLongwaveCoolingC;

  final bool anchorCalibrationApplied;
  final int anchorsUsedCount;
  final int nivoseAnchorsCount;
  final HorizonProfile? horizon;
  final BeraBulletin? bera;
  final SnowStratigraphySummary stratigraphy;
  final List<SnowTimelineEvent> timelineEvents;
  final bool isOfflinePack;
  final SnowAlgorithmConfig config;

  String get aspectCardinal {
    const dirs = <String>['N', 'NE', 'E', 'SE', 'S', 'SO', 'O', 'NO'];
    final idx = (((aspectDeg % 360) + 360) % 360 / 45.0).round() % 8;
    return dirs[idx];
  }

  double get totalMeltMm =>
      totalThermalMeltMm + totalSolarMeltMm + totalRainMeltMm;

  /// Indice de confiance opérationnel selon l'écart brut vs recalé, le volume météo
  /// et la concordance avec le BERA officiel (`<QUALITE>`).
  String get confidenceLabel {
    if (weatherHoursCount < 24) return 'Faible (historique court)';
    if (!anchorCalibrationApplied) return 'Moyen (physique pure)';
    final diff = (finalProfile.depthCm - rawPhysicalDepthCm).abs();
    final rel = finalProfile.depthCm > 10.0 ? diff / finalProfile.depthCm : 0.0;
    if (anchorsUsedCount >= 3 && rel < 0.35) return 'Élevé';
    if (rel < 0.65) return 'Moyen';
    return 'Faible (fort recalage)';
  }

  /// Croisement déterministe entre la qualité physique simulée et la section
  /// `<QUALITE>` du BERA officiel du massif (`null` si aucun BERA disponible).
  String? get beraQualityCrossCheck {
    final summary = bera?.snowpackSummary.toLowerCase() ?? '';
    if (summary.isEmpty || finalProfile.quality == SnowQuality.bare) return null;

    final mentionsPowder =
        summary.contains('poudr') || summary.contains('fraîch') || summary.contains('fraich');
    final mentionsWet =
        summary.contains('humid') || summary.contains('lourd') || summary.contains('pourri');
    final mentionsSpring =
        summary.contains('printemps') || summary.contains('moquette') || summary.contains('transform');
    final mentionsCrustOrHard =
        summary.contains('croût') || summary.contains('crout') || summary.contains('dure') || summary.contains('regel');
    final mentionsWind =
        summary.contains('vent') || summary.contains('carton') || summary.contains('plaque');

    final agrees = switch (finalProfile.quality) {
      SnowQuality.powder => mentionsPowder,
      SnowQuality.wet => mentionsWet || mentionsSpring,
      SnowQuality.springCorn => mentionsSpring || mentionsWet || mentionsCrustOrHard,
      SnowQuality.hardFrozen || SnowQuality.crust => mentionsCrustOrHard || mentionsSpring,
      SnowQuality.windPacked => mentionsWind || mentionsCrustOrHard,
      SnowQuality.settled => !mentionsWet,
      SnowQuality.bare => true,
    };

    if (agrees) return 'Concordant avec le BERA (${bera!.massifName})';
    return 'Vigilance : nuance possible par rapport au BERA (${bera!.massifName})';
  }

  /// Indique si la pente a subi une érosion au vent ou une surcharge sous le vent.
  String get windExposureLabel {
    if (!config.enableWindEffect || windWorked < 0.15) return 'Neutre';
    if (leewardLoadBalance > 0.25) return 'Sous le vent (surcharge / plaques)';
    if (leewardLoadBalance < -0.25) return 'Au vent (érodé / durci)';
    return 'Exposé (vent variable)';
  }

  /// Étapes de l'arbre de décision V4 évaluées dans l'ordre exact de `_toProfile`.
  List<SnowDecisionStep> get decisionSteps {
    final p = finalProfile;
    final isSupporting = isSubsurfaceSupporting || meltFreezeCycles >= 3;
    final effectiveWetThreshold = isSupporting
        ? math.max(config.wetLiquidThresholdMm, 2.0)
        : config.wetLiquidThresholdMm;
    final depthBare = p.depthCm < config.bareSnowThresholdCm;
    final isWet = !depthBare &&
        p.surfaceTempC >= -0.5 &&
        (isSupporting
            ? (subLiquidMm > config.wetLiquidThresholdMm * 1.15 ||
                p.liquidWaterMm > effectiveWetThreshold)
            : p.liquidWaterMm > config.wetLiquidThresholdMm);
    final isSpring = !depthBare &&
        !isWet &&
        isSupporting &&
        (skinLiquidMm > 0.0 ? skinLiquidMm >= 0.22 : p.liquidWaterMm >= 0.35) &&
        p.surfaceTempC >= -0.5 &&
        p.recentSnowCm < 5.0;
    final isHardFrozen = !depthBare &&
        !isWet &&
        !isSpring &&
        isSupporting &&
        crustStrengthMm >= config.crustThresholdMm &&
        (skinLiquidMm > 0.0 ? skinLiquidMm < 0.20 : p.liquidWaterMm < 0.25);
    final isCrust = !depthBare &&
        !isWet &&
        !isSpring &&
        !isHardFrozen &&
        crustStrengthMm >= config.crustThresholdMm;
    final isWind = !depthBare &&
        !isWet &&
        !isSpring &&
        !isHardFrozen &&
        !isCrust &&
        config.enableWindEffect &&
        windWorked > config.windPackedThreshold;
    final isPowder = !depthBare &&
        !isWet &&
        !isSpring &&
        !isHardFrozen &&
        !isCrust &&
        !isWind &&
        (p.recentSnowCm >= config.recentPowderThresholdCm ||
            (p.recentSnowCm >= 4.0 &&
                surfaceDensityKgM3 < config.powderMaxDensityKgM3 &&
                p.liquidWaterMm < 0.2));
    final isSettled = !depthBare &&
        !isWet &&
        !isSpring &&
        !isHardFrozen &&
        !isCrust &&
        !isWind &&
        !isPowder;

    return <SnowDecisionStep>[
      SnowDecisionStep(
        label: 'Sol nu',
        conditionText:
            'Hauteur ${p.depthCm.toStringAsFixed(1)} cm < seuil ${config.bareSnowThresholdCm.round()} cm',
        matched: depthBare,
      ),
      SnowDecisionStep(
        label: 'Neige humide',
        conditionText:
            'Eau liquide ${p.liquidWaterMm.toStringAsFixed(1)} mm > ${effectiveWetThreshold.toStringAsFixed(1)} mm et T° surf ${p.surfaceTempC.toStringAsFixed(1)} °C >= -0,5 °C',
        matched: isWet,
      ),
      SnowDecisionStep(
        label: 'Moquette (Printemps)',
        conditionText:
            '$meltFreezeCycles cycles (>= 2), eau ${p.liquidWaterMm.toStringAsFixed(1)} mm (0,35..${config.wetLiquidThresholdMm.toStringAsFixed(1)}), T° surf ${p.surfaceTempC.toStringAsFixed(1)} °C >= -0,5 °C et fraîche < 5 cm',
        matched: isSpring,
      ),
      SnowDecisionStep(
        label: 'Neige dure / gelée',
        conditionText:
            '$meltFreezeCycles cycles (>= 3), regel ${crustStrengthMm.toStringAsFixed(1)} mm (>= ${config.crustThresholdMm.toStringAsFixed(1)}) et surface sèche',
        matched: isHardFrozen,
      ),
      SnowDecisionStep(
        label: 'Croûte de regel',
        conditionText:
            'Glace regelée ${crustStrengthMm.toStringAsFixed(1)} mm >= ${config.crustThresholdMm.toStringAsFixed(1)} mm et fraîche ${p.recentSnowCm.toStringAsFixed(1)} cm < ${config.recentPowderThresholdCm.round()} cm',
        matched: isCrust,
      ),
      SnowDecisionStep(
        label: 'Neige ventée / cartonnée',
        conditionText: config.enableWindEffect
            ? 'Indice vent ${(windWorked * 100).round()} % > ${(config.windPackedThreshold * 100).round()} % ($windExposureLabel)'
            : 'Effet du vent désactivé',
        matched: isWind,
      ),
      SnowDecisionStep(
        label: 'Poudre fraîche',
        conditionText:
            'Fraîche ${p.recentSnowCm.toStringAsFixed(1)} cm >= ${config.recentPowderThresholdCm.round()} cm ou densité surface ${surfaceDensityKgM3.round()} < ${config.powderMaxDensityKgM3.round()} kg/m³',
        matched: isPowder,
      ),
      SnowDecisionStep(
        label: 'Froide tassée',
        conditionText:
            'Manteau sec et froid mais densifié (${surfaceDensityKgM3.round()} kg/m³) sans chute fraîche récente',
        matched: isSettled,
      ),
    ];
  }

  /// Synthèse déterministe détaillée en français expliquant le diagnostic sans IA.
  String get diagnosticSummary {
    final p = finalProfile;
    final alt = elevationM.round();
    final slp = slopeDeg.round();
    final depth = p.depthCm.round();

    final base = switch (p.quality) {
      SnowQuality.bare =>
        'À $alt m (pente $slp°, expo $aspectCardinal), la hauteur estimée '
            '(${p.depthCm.toStringAsFixed(1)} cm) reste sous le seuil d\'enneigement '
            '(${config.bareSnowThresholdCm.round()} cm). Le terrain est classé déneigé.',
      SnowQuality.wet =>
        'Manteau d\'environ $depth cm à $alt m ($aspectCardinal, $slp°) fortement humidifié : '
            'la couche active de surface retient ${p.liquidWaterMm.toStringAsFixed(1)} mm d\'eau liquide '
            '(seuil ${config.wetLiquidThresholdMm.toStringAsFixed(1)} mm), indiquant une neige lourde ou soupe.',
      SnowQuality.springCorn =>
        'Manteau d\'environ $depth cm à $alt m ($aspectCardinal, $slp°) en régime de moquette : '
            '$meltFreezeCycles cycles gel/dégel ont densifié la neige (${averageDensityKgM3.round()} kg/m³) '
            'et la fine pellicule de surface (${p.liquidWaterMm.toStringAsFixed(1)} mm) est en décaillage.',
      SnowQuality.hardFrozen =>
        'Manteau d\'environ $depth cm à $alt m ($aspectCardinal, $slp°) en neige dure/gelée (regel portant) : '
            '$meltFreezeCycles cycles gel/dégel et ${crustStrengthMm.toStringAsFixed(1)} mm de regel en surface '
            '(couteaux/crampons recommandés avant décaillage).',
      SnowQuality.crust =>
        'Manteau d\'environ $depth cm à $alt m ($aspectCardinal, $slp°) présentant une croûte de regel '
            '(${crustStrengthMm.toStringAsFixed(1)} mm d\'équivalent glace). La fraîche récente '
            '(${p.recentSnowCm.toStringAsFixed(1)} cm) ne suffit pas (< ${config.recentPowderThresholdCm.round()} cm) à la masquer.',
      SnowQuality.windPacked =>
        'Manteau d\'environ $depth cm à $alt m ($aspectCardinal, $slp°) travaillé par le vent '
            '(indice ${(windWorked * 100).round()} %, profil : $windExposureLabel).',
      SnowQuality.powder =>
        'Manteau d\'environ $depth cm à $alt m ($aspectCardinal, $slp°) en poudre fraîche '
            '(fraîche ${p.recentSnowCm.toStringAsFixed(1)} cm, densité de surface ${surfaceDensityKgM3.round()} kg/m³, '
            'T° surface ${p.surfaceTempC.toStringAsFixed(1)} °C).',
      SnowQuality.settled =>
        'Manteau d\'environ $depth cm à $alt m ($aspectCardinal, $slp°) sec et froid mais tassé '
            '(densité de surface ${surfaceDensityKgM3.round()} kg/m³, pas de chute fraîche récente).',
    };

    final windNote = leewardLoadBalance > 0.35
        ? ' Vigilance : pente sous le vent ayant accumulé de la neige transportée (plaques potentielles).'
        : '';

    final facetNote = facetIndex > 0.35
        ? ' Métamorphisme de gradient marqué (${(facetIndex * 100).round()} %) : risque de faces planes / faible cohésion en froid sec.'
        : '';

    final activeBera = bera;
    var beraNote = '';
    if (activeBera != null && activeBera.riskMax > 0) {
      final altLim = activeBera.altitudeLimitM;
      final localRisk = (altLim != null && elevationM < altLim)
          ? activeBera.riskLow
          : activeBera.riskHigh;
      final isAspectCritical =
          activeBera.dangerousAspects.contains(aspectCardinal);
      beraNote = isAspectCritical
          ? ' BERA ${activeBera.massifName} : risque $localRisk/5 à cette altitude et orientation $aspectCardinal signalée comme critique — vigilance accrue.'
          : ' BERA ${activeBera.massifName} : risque $localRisk/5 à cette altitude.';
    }

    final meltNote = totalMeltMm > 1.0
        ? ' Sur $weatherHoursCount h simulées, la fonte cumulée (${totalMeltMm.round()} mm SWE) est dominée par ${_dominantMeltSource()}.'
        : ' Sur $weatherHoursCount h simulées, la fonte cumulée reste négligeable.';

    final calNote = anchorCalibrationApplied
        ? ' Hauteur recalée (PAVA) sur $anchorsUsedCount ancre(s) (brut physique : ${rawPhysicalDepthCm.round()} cm, confiance : $confidenceLabel).'
        : ' Hauteur issue à 100 % du moteur physique pur (confiance : $confidenceLabel).';

    return '$base$windNote$facetNote$beraNote$meltNote$calNote';
  }

  String _dominantMeltSource() {
    if (totalSolarMeltMm >= totalThermalMeltMm &&
        totalSolarMeltMm >= totalRainMeltMm) {
      return 'le rayonnement solaire (${totalSolarMeltMm.round()} mm)';
    }
    if (totalThermalMeltMm >= totalRainMeltMm) {
      return 'la température de l\'air (${totalThermalMeltMm.round()} mm)';
    }
    return 'les épisodes de pluie (${totalRainMeltMm.round()} mm)';
  }
}
