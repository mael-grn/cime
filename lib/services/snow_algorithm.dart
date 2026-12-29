// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:math' as math;
import 'package:cime/enums/snow_quality.dart';
import 'package:cime/models/bera_bulletin.dart';
import 'package:cime/models/snow_algorithm_config.dart';
import 'package:cime/models/snow_analysis_report.dart';
import 'package:cime/models/snow_lookup_table.dart';
import 'package:cime/models/snow_profile.dart';
import 'package:cime/models/snow_timeline_event.dart';
import 'package:cime/models/snow_stratigraphy.dart';
import 'package:cime/models/weather_hour.dart';
import 'package:cime/utils/dem_horizon_utils.dart';
import 'package:cime/utils/snow_timeline_tracker.dart';

/// Paramètres sérialisables envoyés à l'Isolate pour l'analyse détaillée d'un point.
final class SnowPointAnalysisInput {
  const SnowPointAnalysisInput({
    required this.sectorKey,
    required this.lat,
    required this.lng,
    required this.elevationM,
    required this.slopeDeg,
    required this.aspectDeg,
    required this.hours,
    this.anchors = const <SnowAnchorPoint>[],
    this.nivoseAnchorsCount = 0,
    this.horizon,
    this.bera,
    this.targetTimeUtc,
    this.isOfflinePack = false,
    this.config = SnowAlgorithmConfig.defaults,
    this.localWindByEpoch = const <int, ({double windKmh, double gustsKmh})>{},
  });

  final String sectorKey;
  final double lat;
  final double lng;
  final double elevationM;
  final double slopeDeg;
  final double aspectDeg;
  final List<WeatherHour> hours;
  final List<SnowAnchorPoint> anchors;
  final int nivoseAnchorsCount;
  final HorizonProfile? horizon;
  final BeraBulletin? bera;
  final DateTime? targetTimeUtc;
  final bool isOfflinePack;
  final SnowAlgorithmConfig config;
  final Map<int, ({double windKmh, double gustsKmh})> localWindByEpoch;
}

/// Paramètres sérialisables envoyés à l'Isolate de simulation.
final class SnowSimulationInput {
  const SnowSimulationInput({
    required this.sectorKey,
    required this.centerLat,
    required this.centerLng,
    required this.hours,
    this.anchors = const <SnowAnchorPoint>[],
    this.targetTimeUtc,
    this.config = SnowAlgorithmConfig.defaults,
  });

  final String sectorKey;
  final double centerLat;
  final double centerLng;
  final List<WeatherHour> hours;
  final List<SnowAnchorPoint> anchors;
  final DateTime? targetTimeUtc;
  final SnowAlgorithmConfig config;
}

final class _SlopeState {
  double sweMm = 0.0;
  double depthCm = 0.0;
  double surfaceDensityKgM3 = 100.0; // Pellicule de surface (0-4 cm)
  double subDensityKgM3 = 120.0; // Sous-couche portante (4-25 cm)
  double albedo = 0.82;
  double coldContentMm = 0.0;
  double recentSnowCm = 0.0;
  double skinLiquidMm = 0.0; // Eau liquide pellicule (0-4 cm)
  double subLiquidMm = 0.0; // Eau liquide sous-couche (4-25 cm)
  double surfaceLiquidMm = 0.0; // Somme skinLiquidMm + subLiquidMm
  double crustStrengthMm = 0.0; // Regel pellicule (0-4 cm)
  double subFrozenStrengthMm = 0.0; // Cohésion/regel sous-couche (4-25 cm)
  double windWorked = 0.0;
  double leewardLoadBalance = 0.0; // >0 sous le vent (plaque), <0 au vent (érodé)
  double facetIndex = 0.0;
  double buriedWeakLayerStrength = 0.0;
  double buriedCrustMm = 0.0;
  double deepWetnessMm = 0.0;
  double lastSurfaceTempC = 0.0;
  double meltFreezeCycles = 0.0;
  double refrozenSinceWetMm = 0.0;
  bool wasWetLastStep = false;
  double totalSnowfallSweMm = 0.0;
  double totalRainMm = 0.0;
  double totalThermalMeltMm = 0.0;
  double totalSolarMeltMm = 0.0;
  double totalRainMeltMm = 0.0;

  bool get isSubsurfaceSupporting =>
      subDensityKgM3 >= 300.0 ||
      subFrozenStrengthMm >= 1.0 ||
      meltFreezeCycles >= 3.0;
}

/// Algorithme physique V4 complet et isolé de calcul d'enneigement (hauteur & qualité) :
/// 1. Géométrie solaire centrée Open-Meteo (-30 min) + direct/diffus/réfléchi
/// 2. Gradient thermique dynamique (iso-0°C / inversions) + bulbe humide Stull + isothermie
/// 3. Bilan énergétique net unifié (SW + LW 24h + thermique + turbulent + pluie)
/// 4. Couche active de surface (drainage gravitaire, regel réaliste, croûte continue)
/// 5. Vent signé (érosion au vent vs surcharge/plaques sous le vent) + tassement 2 régimes
/// 6. Typologie ski de rando 8 classes + recalage isotonique PAVA multi-altitudes.
abstract final class SnowAlgorithm {
  static const double _degToRad = math.pi / 180.0;
  static const double _orographicCapM = 2900.0;

  /// Simule les 544 pentes virtuelles sur toute la série horaire (exécutable via `compute`).
  static SnowLookupTable simulate(SnowSimulationInput input) {
    final nowUtc = input.targetTimeUtc ?? DateTime.now().toUtc();
    final cfg = input.config;

    if (input.hours.isEmpty) {
      return SnowLookupTable(
        sectorKey: input.sectorKey,
        centerLat: input.centerLat,
        centerLng: input.centerLng,
        computedAtUtc: nowUtc,
        seasonStartUtc: nowUtc,
        weatherHoursCount: 0,
        profiles: List<SnowProfile>.filled(
          SnowLookupTable.totalProfiles,
          SnowProfile.bare,
          growable: false,
        ),
        bareSnowThresholdCm: cfg.bareSnowThresholdCm,
        enableSlopeHolding: cfg.enableSlopeHolding,
        slopeHoldingStartDeg: cfg.slopeHoldingStartDeg,
        slopeHoldingZeroDeg: cfg.slopeHoldingZeroDeg,
      );
    }

    final states = List<_SlopeState>.generate(
      SnowLookupTable.totalProfiles,
      (_) => _SlopeState(),
      growable: false,
    );
    final radBuffer = List<double>.filled(
      SnowLookupTable.aspectCount * SnowLookupTable.slopeCount,
      0.0,
    );
    final svfBuffer = List<double>.generate(
      SnowLookupTable.slopeCount,
      (s) => _skyViewFactor(SnowLookupTable.slopeClassesDeg[s]),
      growable: false,
    );

    var processedHours = 0;
    SnowAnchorPoint? latestSeriesAnchor;

    for (final hour in input.hours) {
      if (hour.timeUtc.isAfter(nowUtc)) break;
      processedHours++;
      final depthCm = hour.modelSnowDepthCm;
      if (depthCm != null) {
        latestSeriesAnchor = SnowAnchorPoint(
          elevationM: hour.modelElevationM,
          depthCm: depthCm,
        );
      }

      for (var asp = 0; asp < SnowLookupTable.aspectCount; asp++) {
        final aspectDeg = asp * 45.0;
        for (var slp = 0; slp < SnowLookupTable.slopeCount; slp++) {
          final slopeDeg = SnowLookupTable.slopeClassesDeg[slp];
          radBuffer[asp * SnowLookupTable.slopeCount + slp] =
              effectiveSlopeRadiationWm2(
            utcTime: hour.timeUtc,
            latDeg: input.centerLat,
            lngDeg: input.centerLng,
            slopeDeg: slopeDeg,
            aspectDeg: aspectDeg,
            directHorizontalWm2: hour.directRadiationWm2,
            diffuseWm2: hour.diffuseRadiationWm2,
          );
        }
      }

      final basePrecipMm = _resolvePrecipMm(hour);
      final baseLapse = _baseLapsePerM(hour, cfg);
      final lapse = _effectiveLapsePerM(hour, cfg, baseLapse);

      for (var alt = 0; alt < SnowLookupTable.altitudeCount; alt++) {
        final altitudeM =
            (SnowLookupTable.minAltitudeM + alt * SnowLookupTable.altitudeStepM)
                .toDouble();
        final localTempC = _localTempAtAltitude(
          hour: hour,
          altitudeM: altitudeM,
          lapsePerM: lapse,
          baseLapsePerM: baseLapse,
        );
        final localRh = _effectiveRhPct(hour.relativeHumidityPct, basePrecipMm);
        final orographic = _orographicFactor(altitudeM, hour.modelElevationM, cfg);
        final precipMm = basePrecipMm * orographic;
        final rawPhaseTempC =
            cfg.enableWetBulb ? wetBulbTempC(localTempC, localRh) : localTempC;
        final isoCooling = precipMm > 1.5
            ? math.min(0.8, 0.12 * (precipMm - 1.5))
            : 0.0;
        final phaseTempC = rawPhaseTempC - isoCooling;
        final snowFraction = _snowFractionFromPhaseTemp(
          phaseTempC,
          cfg.rainSnowThresholdC,
        );
        final localWindKmh = _altitudeWindKmh(
          hour.windSpeedKmh,
          altitudeM,
          hour.modelElevationM,
          wind800hPaKmh: hour.windSpeed800hPaKmh,
        );
        final effWindDir = _altitudeWindDirDeg(
          hour.windDirectionDeg,
          altitudeM,
          windDir800hPaDeg: hour.windDir800hPaDeg,
        );

        for (var asp = 0; asp < SnowLookupTable.aspectCount; asp++) {
          final aspectDeg = asp * 45.0;
          final windCos = _signedWindCosine(effWindDir, aspectDeg);

          for (var slp = 0; slp < SnowLookupTable.slopeCount; slp++) {
            final slopeDeg = SnowLookupTable.slopeClassesDeg[slp];
            final slopeRad = radBuffer[asp * SnowLookupTable.slopeCount + slp];
            final state = states[SnowLookupTable.indexOf(alt, asp, slp)];

            _stepHour(
              state: state,
              hour: hour,
              altitudeM: altitudeM,
              localTempC: localTempC,
              localRhPct: localRh,
              phaseTempC: phaseTempC,
              snowFraction: snowFraction,
              precipMm: precipMm,
              localWindKmh: localWindKmh,
              slopeDeg: slopeDeg,
              skyViewFactor: svfBuffer[slp],
              slopeRadWm2: slopeRad,
              signedWindCos: windCos,
              cfg: cfg,
            );
          }
        }
      }
    }

    final rawProfiles = List<SnowProfile>.generate(
      SnowLookupTable.totalProfiles,
      (i) => _toProfile(states[i], cfg),
      growable: false,
    );

    final effectiveAnchors = input.anchors.isNotEmpty
        ? input.anchors
        : <SnowAnchorPoint>[?latestSeriesAnchor];
    final calibratedProfiles = cfg.enableAnchorCalibration
        ? calibrateAnchors(
            rawProfiles: rawProfiles,
            anchors: effectiveAnchors,
            bareSnowThresholdCm: cfg.bareSnowThresholdCm,
          )
        : rawProfiles;

    return SnowLookupTable(
      sectorKey: input.sectorKey,
      centerLat: input.centerLat,
      centerLng: input.centerLng,
      computedAtUtc: nowUtc,
      seasonStartUtc: input.hours.first.timeUtc,
      weatherHoursCount: processedHours,
      profiles: calibratedProfiles,
      bareSnowThresholdCm: cfg.bareSnowThresholdCm,
      enableSlopeHolding: cfg.enableSlopeHolding,
      slopeHoldingStartDeg: cfg.slopeHoldingStartDeg,
      slopeHoldingZeroDeg: cfg.slopeHoldingZeroDeg,
    );
  }

  /// Température de bulbe humide (formule empirique de Stull, 2011).
  static double wetBulbTempC(double tempC, double relativeHumidityPct) {
    final rh = relativeHumidityPct.clamp(5.0, 100.0);
    return tempC * math.atan(0.151977 * math.sqrt(rh + 8.313659)) +
        math.atan(tempC + rh) -
        math.atan(rh - 1.676331) +
        0.00391838 * math.pow(rh, 1.5).toDouble() * math.atan(0.023101 * rh) -
        4.686035;
  }

  /// Calcule l'élévation et l'azimut solaire (radians, azimut 0 = Nord, sens horaire).
  static ({double elevationRad, double azimuthRad}) solarPosition({
    required DateTime utcTime,
    required double latDeg,
    required double lngDeg,
  }) {
    final dayOfYear = _dayOfYear(utcTime);
    final fractionalHour = utcTime.hour + utcTime.minute / 60.0;
    final gamma = 2.0 *
        math.pi /
        365.0 *
        (dayOfYear - 1 + (fractionalHour - 12.0) / 24.0);

    final eqTimeMin = 229.18 *
        (0.000075 +
            0.001868 * math.cos(gamma) -
            0.032077 * math.sin(gamma) -
            0.014615 * math.cos(2 * gamma) -
            0.040849 * math.sin(2 * gamma));

    final declRad = 0.006918 -
        0.399912 * math.cos(gamma) +
        0.070257 * math.sin(gamma) -
        0.006758 * math.cos(2 * gamma) +
        0.000907 * math.sin(2 * gamma) -
        0.002697 * math.cos(3 * gamma) +
        0.00148 * math.sin(3 * gamma);

    final trueSolarTimeMin =
        (fractionalHour * 60.0 + eqTimeMin + 4.0 * lngDeg) % 1440.0;
    final hourAngleRad = ((trueSolarTimeMin / 4.0) - 180.0) * _degToRad;
    final latRad = latDeg * _degToRad;

    final sinElev = (math.sin(latRad) * math.sin(declRad) +
            math.cos(latRad) * math.cos(declRad) * math.cos(hourAngleRad))
        .clamp(-1.0, 1.0);
    final elevRad = math.asin(sinElev);

    final cosElev = math.cos(elevRad);
    if (cosElev < 1e-6) {
      return (elevationRad: elevRad, azimuthRad: math.pi);
    }

    final cosAz = ((math.sin(declRad) - math.sin(latRad) * sinElev) /
            (math.cos(latRad) * cosElev))
        .clamp(-1.0, 1.0);
    var azRad = math.acos(cosAz);
    if (hourAngleRad > 0) {
      azRad = 2.0 * math.pi - azRad;
    }
    return (elevationRad: elevRad, azimuthRad: azRad);
  }

  /// Rayonnement solaire effectif reçu par une pente (W/m²) :
  /// direct (centré à -30 min Open-Meteo) + diffus × SVF + réfléchi par le terrain.
  static double effectiveSlopeRadiationWm2({
    required DateTime utcTime,
    required double latDeg,
    required double lngDeg,
    required double slopeDeg,
    required double aspectDeg,
    required double directHorizontalWm2,
    required double diffuseWm2,
    HorizonProfile? horizon,
  }) {
    if (directHorizontalWm2 <= 0.1 && diffuseWm2 <= 0.1) return 0.0;

    final centeredUtc = utcTime.subtract(const Duration(minutes: 30));
    final pos =
        solarPosition(utcTime: centeredUtc, latDeg: latDeg, lngDeg: lngDeg);
    final slopeRad = slopeDeg * _degToRad;
    final slopeSvf = _skyViewFactor(slopeDeg);
    final svf = horizon != null
        ? math.min(slopeSvf, horizon.skyViewFactor)
        : slopeSvf;
    final diffuseOnSlope = diffuseWm2 * svf;
    final reflectedOnSlope =
        0.55 * (directHorizontalWm2 + diffuseWm2) * (1.0 - svf);

    if (pos.elevationRad <= 0.02 || directHorizontalWm2 <= 0.1) {
      return diffuseOnSlope + reflectedOnSlope;
    }

    // Masque d'ombre portée topographique 360° (relief environnant).
    if (horizon != null && horizon.isShaded(pos.azimuthRad, pos.elevationRad)) {
      return diffuseOnSlope + reflectedOnSlope;
    }

    final aspectRad = aspectDeg * _degToRad;
    final sinSun = math.sin(pos.elevationRad);
    final cosSun = math.cos(pos.elevationRad);
    final cosIncidence = math.cos(slopeRad) * sinSun +
        math.sin(slopeRad) * cosSun * math.cos(pos.azimuthRad - aspectRad);

    if (cosIncidence <= 0.0) {
      return diffuseOnSlope + reflectedOnSlope;
    }

    final directOnSlope = math.min(
      directHorizontalWm2 * (cosIncidence / math.max(sinSun, 0.08)),
      1150.0 * cosIncidence,
    );
    return directOnSlope + diffuseOnSlope + reflectedOnSlope;
  }

  static double _skyViewFactor(double slopeDeg) {
    final c = math.cos((slopeDeg * _degToRad) * 0.5);
    return c * c;
  }

  static double _resolvePrecipMm(WeatherHour hour) {
    if (hour.precipitationMm > 0.0) return hour.precipitationMm;
    if (hour.snowfallCm > 0.0) return hour.snowfallCm * (10.0 / 7.0);
    return 0.0;
  }

  static double _effectiveRhPct(double rawRhPct, double basePrecipMm) {
    if (basePrecipMm >= 1.5) return math.max(rawRhPct, 90.0);
    if (basePrecipMm > 0.2) return math.max(rawRhPct, 75.0);
    return rawRhPct;
  }

  /// Point de rosée précis (Magnus-Tetens, robuste même par foehn sec < 50 % HR).
  static double _dewPointC(double tempC, double rhPct) {
    final rh = rhPct.clamp(5.0, 100.0);
    const a = 17.625;
    const b = 243.04;
    final gamma = math.log(rh / 100.0) + (a * tempC) / (b + tempC);
    return (b * gamma) / (a - gamma);
  }

  static double _baseLapsePerM(WeatherHour hour, SnowAlgorithmConfig cfg) {
    if (!cfg.enableLapseRate) return 0.0;
    final baseCPerKm =
        (hour.precipitationMm > 0.1 || hour.cloudCoverPct > 75.0)
            ? cfg.moistLapseCPerKm
            : cfg.dryLapseCPerKm;
    return baseCPerKm / 1000.0;
  }

  static double _effectiveLapsePerM(
    WeatherHour hour,
    SnowAlgorithmConfig cfg,
    double baseLapsePerM,
  ) {
    if (!cfg.enableLapseRate) return baseLapsePerM;

    // 1. Priorité au vrai gradient vertical 850/700 hPa (détecte les vraies inversions).
    final upperLapse = hour.upperAirLapsePerM;
    if (upperLapse != null) {
      if (upperLapse < 0.0005) return upperLapse;
      return upperLapse * 0.70 + baseLapsePerM * 0.30;
    }

    if (!cfg.useFreezingLevelLapse) return baseLapsePerM;
    // Ignore freezingLevelM <= 50 m (plancher mer/sol quand toute la colonne est négative).
    if (hour.freezingLevelM <= 50.0) return baseLapsePerM;

    final dz = hour.freezingLevelM - hour.modelElevationM;
    if (dz.abs() >= 300.0 && hour.temperatureC.abs() >= 0.5) {
      final impliedCPerKm = (hour.temperatureC / (dz / 1000.0)).clamp(-3.0, 9.5);
      // Préserve le signe négatif d'une vraie inversion thermique (ne pas diluer
      // dans un gradient positif de +6,6 °C/km).
      if (impliedCPerKm < 0.5) {
        return impliedCPerKm / 1000.0;
      }
      final baseCPerKm = baseLapsePerM * 1000.0;
      final blended = impliedCPerKm * 0.65 + baseCPerKm * 0.35;
      return blended / 1000.0;
    }
    return baseLapsePerM;
  }

  /// Extrapole la température en altitude en bornant les inversions thermiques
  /// de vallée à +800 m au-dessus du point modèle (puis gradient standard au-delà).
  static double _localTempAtAltitude({
    required WeatherHour hour,
    required double altitudeM,
    required double lapsePerM,
    required double baseLapsePerM,
  }) {
    final dh = altitudeM - hour.modelElevationM;
    if (lapsePerM < 0.0 && dh > 800.0) {
      final invTopTemp = hour.temperatureC - 800.0 * lapsePerM;
      return invTopTemp - (dh - 800.0) * baseLapsePerM;
    }
    return hour.temperatureC - dh * lapsePerM;
  }

  static double _orographicFactor(
    double altitudeM,
    double modelElevationM,
    SnowAlgorithmConfig cfg,
  ) {
    if (!cfg.enableOrographic) return 1.0;
    final effectiveAlt = math.min(altitudeM, _orographicCapM);
    final effectiveModel = math.min(modelElevationM, _orographicCapM);
    return (1.0 + (effectiveAlt - effectiveModel) * (cfg.orographicPctPerKm / 100000.0))
        .clamp(0.55, 1.8);
  }

  static double _altitudeWindKmh(
    double baseWindKmh,
    double altitudeM,
    double modelElevationM, {
    double? wind800hPaKmh,
  }) {
    final scale = (1.0 + 0.30 * (altitudeM - modelElevationM) / 1000.0)
        .clamp(0.65, 2.0);
    final extrapolated = baseWindKmh * scale;
    if (wind800hPaKmh == null || altitudeM < 1500.0) return extrapolated;
    // Blend progressif vers le vrai vent libre 800 hPa (~2000 m) en altitude.
    final upperWeight = ((altitudeM - 1500.0) / 1000.0).clamp(0.0, 0.75);
    return extrapolated * (1.0 - upperWeight) + wind800hPaKmh * upperWeight;
  }

  static double? _altitudeGustKmh({
    required double? baseGustKmh,
    required double baseWindKmh,
    required double localWindKmh,
    required double topoWindFactor,
  }) {
    if (baseGustKmh == null) return null;
    // Ajoute l'excédent turbulent (rafale - vent moyen) au vent local sans
    // cumuler deux fois l'extrapolation d'altitude et le facteur crête.
    final baseSurplus = math.max(0.0, baseGustKmh - baseWindKmh);
    final topoGustFactor = topoWindFactor.clamp(0.75, 1.20);
    return localWindKmh + baseSurplus * topoGustFactor;
  }

  static double _altitudeWindDirDeg(
    double baseWindDirDeg,
    double altitudeM, {
    double? windDir800hPaDeg,
  }) {
    if (windDir800hPaDeg == null || altitudeM < 1800.0) return baseWindDirDeg;
    return windDir800hPaDeg;
  }

  /// Rétention gravitationnelle continue en cos² tendant vers 0 en paroi raide.
  static double _slopeHoldingFactor(double slopeDeg, SnowAlgorithmConfig cfg) {
    if (!cfg.enableSlopeHolding || slopeDeg <= cfg.slopeHoldingStartDeg) {
      return 1.0;
    }
    final zeroDeg = math.max(cfg.slopeHoldingStartDeg + 5.0, cfg.slopeHoldingZeroDeg);
    if (slopeDeg >= zeroDeg) return 0.0;
    final u = (slopeDeg - cfg.slopeHoldingStartDeg) /
        (zeroDeg - cfg.slopeHoldingStartDeg);
    final c = math.cos(u * math.pi * 0.5);
    return (c * c).clamp(0.0, 1.0);
  }

  static void _stepHour({
    required _SlopeState state,
    required WeatherHour hour,
    required double altitudeM,
    required double localTempC,
    required double localRhPct,
    required double phaseTempC,
    required double snowFraction,
    required double precipMm,
    required double localWindKmh,
    required double slopeDeg,
    required double skyViewFactor,
    required double slopeRadWm2,
    required double signedWindCos,
    required SnowAlgorithmConfig cfg,
  }) {
    final holding = _slopeHoldingFactor(slopeDeg, cfg);
    // Invariance rotationnelle sur terrain plat (< 5°).
    final windAlign = slopeDeg < 5.0 ? 0.75 : (0.55 + 0.45 * signedWindCos.abs());

    final snowSweMm = precipMm * snowFraction * holding;
    final rainMm = precipMm * (1.0 - snowFraction);
    state.totalSnowfallSweMm += snowSweMm;
    state.totalRainMm += rainMm;

    // 1. Décroissance métamorphique physique de la neige fraîche (Arrhenius + soleil absorbé) :
    // une poudre en face Sud ensoleillée s'alourdit/se tasse plus vite qu'à l'ombre.
    final absorbedSwWm2 = (1.0 - state.albedo) * slopeRadWm2;
    final solarDecayBoost = 1.0 + (absorbedSwWm2 / 85.0).clamp(0.0, 1.8);
    final metaDecay = 0.026 *
        math.exp(0.07 * math.min(0.0, state.lastSurfaceTempC)) *
        solarDecayBoost;
    state.recentSnowCm *= (1.0 - metaDecay).clamp(0.85, 1.0);

    // 2. Accumulation fraîche (sans seuil dur > 1.0 mm/h !).
    if (snowSweMm > 0.02) {
      final windMs = localWindKmh / 3.6;
      final windDensityTerm = cfg.enableWindEffect && windMs > 3.5
          ? 28.0 * math.sqrt(windMs - 3.5) * windAlign
          : 0.0;
      final freshDensity = (65.0 +
              55.0 * math.exp(math.min(phaseTempC, 2.0) / 2.6) +
              windDensityTerm)
          .clamp(55.0, 280.0);
      final freshCm = snowSweMm / (freshDensity / 100.0);
      state.sweMm += snowSweMm;
      state.depthCm += freshCm;
      state.recentSnowCm += freshCm;

      // Mélange densité 2 couches : pellicule 0-4 cm (rapide) et sous-couche 4-25 cm (lent).
      final mixSkin = (freshCm / (freshCm + 5.0)).clamp(0.0, 1.0);
      state.surfaceDensityKgM3 =
          state.surfaceDensityKgM3 * (1.0 - mixSkin) + freshDensity * mixSkin;
      final mixSub = (freshCm / (freshCm + 22.0)).clamp(0.0, 1.0);
      state.subDensityKgM3 =
          state.subDensityKgM3 * (1.0 - mixSub) + freshDensity * mixSub;

      // Rafraîchissement continu albédo et enfouissement progressif des traces de surface.
      state.albedo = (state.albedo +
              (0.86 - state.albedo) * (1.0 - math.exp(-snowSweMm / 2.8)))
          .clamp(0.45, 0.86);
      final bury = math.exp(-freshCm / cfg.recentPowderThresholdCm);
      // Mémoire stratigraphique : transfère croûte et faces planes vers les couches enfouies.
      if (state.facetIndex > 0.25 && freshCm > 0.3) {
        state.buriedWeakLayerStrength =
            math.max(state.buriedWeakLayerStrength, state.facetIndex);
      }
      if (state.crustStrengthMm >= cfg.crustThresholdMm && freshCm > 0.3) {
        state.buriedCrustMm =
            math.max(state.buriedCrustMm, state.crustStrengthMm);
        state.subFrozenStrengthMm = math.min(
          8.0,
          math.max(state.subFrozenStrengthMm, state.crustStrengthMm * 0.7),
        );
      }
      state.crustStrengthMm *= bury;
      state.subFrozenStrengthMm *= math.exp(-freshCm / 22.0);
      state.windWorked = (state.windWorked * math.exp(-freshCm / 12.0)).clamp(0.0, 1.0);
      state.leewardLoadBalance *= math.exp(-freshCm / 15.0);
      state.meltFreezeCycles *= math.exp(-freshCm / 10.0);
      state.facetIndex *= bury;
    }

    if (state.sweMm <= 0.1) {
      state.sweMm = 0.0;
      state.depthCm = 0.0;
      state.surfaceDensityKgM3 = 100.0;
      state.subDensityKgM3 = 120.0;
      state.coldContentMm = 0.0;
      state.skinLiquidMm = 0.0;
      state.subLiquidMm = 0.0;
      state.surfaceLiquidMm = 0.0;
      state.crustStrengthMm = 0.0;
      state.subFrozenStrengthMm = 0.0;
      state.recentSnowCm = 0.0;
      state.windWorked = 0.0;
      state.leewardLoadBalance = 0.0;
      state.facetIndex = 0.0;
      state.buriedWeakLayerStrength = 0.0;
      state.buriedCrustMm = 0.0;
      state.deepWetnessMm = 0.0;
      state.meltFreezeCycles = 0.0;
      state.refrozenSinceWetMm = 0.0;
      state.wasWetLastStep = false;
      state.lastSurfaceTempC = localTempC;
      return;
    }

    // 3. Bilan énergétique net unifié (sans double comptage LW ni coupure solaire dure).
    // Utilise la nébulosité IR pondérée par étage (stratus bas bloquant vs cirrus haut transparent).
    final clearFrac = (1.0 - hour.effectiveIrCloudPct / 100.0).clamp(0.0, 1.0);
    final windDamp = 1.0 / (1.0 + 0.04 * localWindKmh);
    final lwCoolingC = cfg.enableLongwaveCooling
        ? clearFrac * cfg.longwaveCoolingC * skyViewFactor * windDamp
        : 0.0;
    final effectiveTempC = localTempC - lwCoolingC;

    // Capacité de refroidissement / regel (air pur + IR net séparés, sans double comptage).
    final airFreezeMm = localTempC < 0.0 ? -0.075 * localTempC : 0.0;
    final lwFreezeMm = lwCoolingC > 0.0 ? 0.18 * lwCoolingC : 0.0;
    final coolingCapMm = airFreezeMm + lwFreezeMm;

    // Sources de fonte (solaire sans coupure à -5,5 °C : réchauffe aussi le contenu en froid).
    final tempMelt = cfg.enableThermalMelt
        ? cfg.thermalMeltFactor * math.max(0.0, effectiveTempC)
        : 0.0;
    final radMelt = (cfg.enableSolarMelt && slopeRadWm2 > 15.0)
        ? cfg.radiativeMeltFactor * (1.0 - state.albedo) * slopeRadWm2
        : 0.0;
    final rainMelt = cfg.enableRainMelt
        ? cfg.rainMeltFactor * rainMm * math.max(0.0, phaseTempC)
        : 0.0;

    // Flux turbulents sensible (foehn) + latent (sublimation/condensation) vs T_surface.
    var turbMelt = 0.0;
    var turbCool = 0.0;
    if (cfg.enableTurbulentFluxes && localWindKmh > 6.0) {
      final windFactor = ((localWindKmh - 6.0) / 36.0).clamp(0.0, 2.0);
      final surfRefC = math.min(0.0, state.lastSurfaceTempC);
      final dewPointC = _dewPointC(localTempC, localRhPct);
      final sensible = 0.065 * windFactor * (localTempC - surfRefC);
      final latent = 0.045 * windFactor * (dewPointC - surfRefC);
      // Sublimation sèche : faible perte de masse réelle.
      if (latent < 0.0 && state.sweMm > 0.5) {
        final sublMm = math.min(state.sweMm * 0.04, -latent * 0.12);
        final sublCm = sublMm / (math.max(80.0, state.surfaceDensityKgM3) / 100.0);
        state.sweMm -= sublMm;
        state.depthCm = math.max(0.0, state.depthCm - sublCm);
      }
      final netTurb = sensible + latent;
      if (netTurb > 0.0) {
        turbMelt = netTurb;
      } else {
        turbCool = -netTurb;
      }
    }

    final totalMeltInput = tempMelt + radMelt + rainMelt + turbMelt;
    final totalCoolInput = coolingCapMm + turbCool;
    final netEnergyMm = totalMeltInput - totalCoolInput;

    // Couche active 2 niveaux : pellicule 0-4 cm (max 14 mm SWE) + sous-couche 4-25 cm (max 55 mm SWE).
    final skinSweMm =
        math.min(state.sweMm, math.min(14.0, 0.04 * state.surfaceDensityKgM3));
    final subSweMm = math.min(
      math.max(0.0, state.sweMm - skinSweMm),
      math.min(55.0, 0.21 * state.subDensityKgM3),
    );
    final maxSkinLiq = math.max(0.7, 0.10 * skinSweMm);
    final maxSubLiq = math.max(1.2, 0.08 * subSweMm);
    final eqColdMm = (0.094 / 15.0) *
        math.min(state.sweMm, 200.0) *
        math.min(15.0, math.max(0.0, -effectiveTempC));

    if (netEnergyMm < 0.0) {
      var freezeCap = -netEnergyMm;

      // Pluie verglaçante sur surface gelée : forme une croûte en pellicule.
      if (rainMm > 0.05 && effectiveTempC < -0.2) {
        final frozenRain = math.min(rainMm, freezeCap);
        state.sweMm += frozenRain;
        state.crustStrengthMm = math.min(8.0, state.crustStrengthMm + frozenRain);
        freezeCap -= frozenRain;
        state.wasWetLastStep = true;
      }

      // 1) Regel prioritaire de la pellicule 0-4 cm (rapide par ciel clair).
      var totalRefrozen = 0.0;
      if (state.skinLiquidMm > 0.03 && freezeCap > 0.0) {
        final refrozenSkin = math.min(state.skinLiquidMm, freezeCap);
        state.skinLiquidMm -= refrozenSkin;
        state.sweMm += refrozenSkin;
        state.crustStrengthMm =
            math.min(8.0, state.crustStrengthMm + refrozenSkin);
        state.surfaceDensityKgM3 =
            math.min(440.0, state.surfaceDensityKgM3 + 14.0 * refrozenSkin);
        freezeCap -= refrozenSkin;
        totalRefrozen += refrozenSkin;
      }

      // 2) Propagation par conduction du regel vers la sous-couche 4-25 cm.
      if (state.subLiquidMm > 0.05 && freezeCap > 0.0) {
        final refrozenSub = math.min(state.subLiquidMm, freezeCap * 0.65);
        state.subLiquidMm -= refrozenSub;
        state.sweMm += refrozenSub;
        state.subFrozenStrengthMm =
            math.min(8.0, state.subFrozenStrengthMm + refrozenSub);
        // Le regel de la sous-couche directement sous la pellicule consolide la croûte portante.
        state.crustStrengthMm =
            math.min(8.0, state.crustStrengthMm + refrozenSub * 0.55);
        state.subDensityKgM3 =
            math.min(480.0, state.subDensityKgM3 + 10.0 * refrozenSub);
        freezeCap -= refrozenSub;
        totalRefrozen += refrozenSub;
      }

      if (totalRefrozen > 0.0 && state.wasWetLastStep) {
        state.refrozenSinceWetMm += totalRefrozen;
        if (state.refrozenSinceWetMm >= 0.30) {
          state.meltFreezeCycles =
              (state.meltFreezeCycles + 1.0).clamp(0.0, 20.0);
          state.wasWetLastStep = false;
          state.refrozenSinceWetMm = 0.0;
        }
      }

      // Surplus de refroidissement stocké dans coldContentMm (borné par eqColdMm).
      if (freezeCap > 0.0 &&
          state.skinLiquidMm <= 0.05 &&
          state.coldContentMm < eqColdMm) {
        state.coldContentMm = math.min(eqColdMm, state.coldContentMm + freezeCap);
      }
      // Inertie thermique de la pellicule 0-4 cm (lissage vs saut instantané).
      final targetT =
          state.skinLiquidMm > 0.08 ? 0.0 : math.min(0.0, effectiveTempC);
      state.lastSurfaceTempC = state.skinLiquidMm > 0.08
          ? 0.0
          : state.lastSurfaceTempC * 0.30 + targetT * 0.70;
    } else if (netEnergyMm > 0.0) {
      var energyMm = netEnergyMm;
      if (state.coldContentMm > 0.0) {
        final used = math.min(state.coldContentMm, energyMm);
        state.coldContentMm -= used;
        energyMm -= used;
      }

      if (energyMm > 0.0) {
        final melted = math.min(state.sweMm, energyMm);
        if (totalMeltInput > 0.0) {
          final scale = melted / totalMeltInput;
          state.totalThermalMeltMm += (tempMelt + turbMelt) * scale;
          state.totalSolarMeltMm += radMelt * scale;
          state.totalRainMeltMm += rainMelt * scale;
        }
        // Épaisseur fondue calculée sur la densité de surface (neige fraîche en haut).
        final surfMeltedCm =
            melted / (math.max(80.0, state.surfaceDensityKgM3) / 100.0);
        final meltedDepthCm = math.min(state.depthCm, surfMeltedCm);
        state.sweMm -= melted;
        state.depthCm = math.max(0.0, state.depthCm - meltedDepthCm);
        state.recentSnowCm = math.max(0.0, state.recentSnowCm - meltedDepthCm);
        if (state.recentSnowCm < 1.0 && state.depthCm > 1.0 && state.sweMm > 0.1) {
          final colDensity = (state.sweMm / state.depthCm) * 100.0;
          state.surfaceDensityKgM3 =
              math.max(state.surfaceDensityKgM3, colDensity * 0.85).clamp(80.0, 480.0);
          state.subDensityKgM3 =
              math.max(state.subDensityKgM3, colDensity * 0.90).clamp(100.0, 480.0);
        }
        state.crustStrengthMm = math.max(0.0, state.crustStrengthMm - melted * 0.90);

        // Répartition eau liquide : remplit d'abord la pellicule 0-4 cm, puis percole en sous-couche.
        final waterIn = melted + rainMm;
        final skinSpace = math.max(0.0, maxSkinLiq - state.skinLiquidMm);
        final toSkin = math.min(waterIn, skinSpace);
        final overflowToSub = waterIn - toSkin;
        state.skinLiquidMm += toSkin;
        if (overflowToSub > 0.0) {
          state.subLiquidMm = math.min(maxSubLiq, state.subLiquidMm + overflowToSub);
          state.subFrozenStrengthMm =
              math.max(0.0, state.subFrozenStrengthMm - overflowToSub * 0.55);
        }
        state.wasWetLastStep = true;
        state.refrozenSinceWetMm = 0.0;
        state.lastSurfaceTempC = 0.0;
      } else {
        if (rainMm > 0.1) {
          final skinSpace = math.max(0.0, maxSkinLiq - state.skinLiquidMm);
          final toSkin = math.min(rainMm, skinSpace);
          state.skinLiquidMm += toSkin;
          state.subLiquidMm =
              math.min(maxSubLiq, state.subLiquidMm + (rainMm - toSkin));
          state.wasWetLastStep = true;
          state.refrozenSinceWetMm = 0.0;
        }
        final targetT =
            state.skinLiquidMm > 0.08 ? 0.0 : math.min(0.0, effectiveTempC);
        state.lastSurfaceTempC = state.skinLiquidMm > 0.08
            ? 0.0
            : state.lastSurfaceTempC * 0.30 + targetT * 0.70;
      }
    } else if (rainMm > 0.1) {
      final skinSpace = math.max(0.0, maxSkinLiq - state.skinLiquidMm);
      final toSkin = math.min(rainMm, skinSpace);
      state.skinLiquidMm += toSkin;
      state.subLiquidMm =
          math.min(maxSubLiq, state.subLiquidMm + (rainMm - toSkin));
      state.wasWetLastStep = true;
      state.refrozenSinceWetMm = 0.0;
      state.lastSurfaceTempC = 0.0;
    }

    // 4. Drainage gravitaire en cascade : pellicule (0-4 cm) -> sous-couche (4-25 cm) -> cœur.
    final irrSkin = 0.025 * skinSweMm;
    if (state.skinLiquidMm > irrSkin) {
      final skinDecay = math.exp(-1.0 / 2.5);
      final nextSkin = irrSkin + (state.skinLiquidMm - irrSkin) * skinDecay;
      final drainedSkin = state.skinLiquidMm - nextSkin;
      state.skinLiquidMm = nextSkin;
      state.subLiquidMm = math.min(maxSubLiq, state.subLiquidMm + drainedSkin);
    }
    final irrSub = 0.025 * subSweMm;
    if (state.subLiquidMm > irrSub) {
      final drainDecay = math.exp(-1.0 / cfg.liquidDrainageTauHours);
      final nextSub = irrSub + (state.subLiquidMm - irrSub) * drainDecay;
      final drainedSub = state.subLiquidMm - nextSub;
      state.subLiquidMm = nextSub;
      state.deepWetnessMm = (state.deepWetnessMm + drainedSub).clamp(0.0, 40.0);
    }
    state.surfaceLiquidMm = state.skinLiquidMm + state.subLiquidMm;
    state.deepWetnessMm *= math.exp(-1.0 / 48.0);
    if (state.deepWetnessMm > 4.0) {
      state.buriedWeakLayerStrength *= 0.96;
      state.buriedCrustMm *= 0.97;
    } else {
      state.buriedWeakLayerStrength *= 0.9992;
      state.buriedCrustMm *= 0.9995;
    }

    // Destruction rapide du caractère poudreux dès qu'il y a humidification/fonte.
    if (state.surfaceLiquidMm > 0.15) {
      state.recentSnowCm *= 0.55;
      state.surfaceDensityKgM3 =
          math.max(state.surfaceDensityKgM3, 210.0);
      state.facetIndex *= 0.85;
    }

    // 5. Vieillissement monotone de l'albédo (jamais de remontée nocturne sans chute).
    final isWetSurface = state.surfaceLiquidMm > 0.25;
    final alphaMin = isWetSurface ? 0.45 : 0.65;
    final alphaTau = isWetSurface ? 72.0 : 240.0;
    if (state.albedo > alphaMin) {
      state.albedo =
          alphaMin + (state.albedo - alphaMin) * math.exp(-1.0 / alphaTau);
    }

    // 6. Métamorphisme de gradient (faces planes / gobelets) + cicatrisation isotherme.
    if (state.depthCm > 5.0 && state.surfaceLiquidMm < 0.1) {
      final gradCPerM = math.max(0.0, -state.lastSurfaceTempC) /
          (state.depthCm / 100.0);
      if (gradCPerM > 10.0) {
        state.facetIndex = (state.facetIndex +
                0.004 * ((gradCPerM - 10.0) / 15.0).clamp(0.0, 1.5))
            .clamp(0.0, 1.0);
      } else if (state.lastSurfaceTempC >= -1.0) {
        state.facetIndex *= 0.992;
      }
    }

    // 7. Tassement à 2 régimes (Anderson 1976 : métamorphisme destructif + fluage visqueux).
    if (cfg.enableCompaction && state.depthCm > 0.5 && state.sweMm > 0.1) {
      final curDensity = (state.sweMm / state.depthCm) * 100.0;
      final maxDensity = state.meltFreezeCycles >= 2.0 ? 500.0 : 450.0;
      final snowT = 0.5 * math.min(0.0, state.lastSurfaceTempC);
      final wetBoost = 1.0 + 1.4 * math.min(1.0, state.surfaceLiquidMm / 2.0);
      final facetBrake = 1.0 - 0.35 * state.facetIndex;

      if (curDensity < maxDensity) {
        final destructive = 0.014 *
            math.exp(0.08 * snowT) *
            math.max(0.0, 1.0 - curDensity / 225.0);
        // Fluage visqueux sous surcharge (Anderson 1976 : c1 ~ 4e-4 h^-1 mm^-1).
        final viscous = 3.8e-4 *
            state.sweMm /
            math.exp(0.021 * curDensity - 0.08 * snowT);
        final relRate = ((destructive + viscous) *
                wetBoost *
                facetBrake *
                cfg.compactionRateMultiplier)
            .clamp(0.0, 0.06);
        final nextDensity = math.min(maxDensity, curDensity * (1.0 + relRate));
        state.depthCm = state.sweMm / (nextDensity / 100.0);
      }

      // Tassement destructif propre à la pellicule 0-4 cm (accéléré par le soleil) et sous-couche.
      final solarCompactBoost = 1.0 + (absorbedSwWm2 / 90.0).clamp(0.0, 1.2);
      if (state.surfaceDensityKgM3 < maxDensity) {
        final surfDestructive = 0.018 *
            math.exp(0.08 * snowT) *
            math.max(0.0, 1.0 - state.surfaceDensityKgM3 / 225.0) *
            solarCompactBoost;
        final surfRate =
            (surfDestructive * wetBoost * facetBrake * cfg.compactionRateMultiplier)
                .clamp(0.0, 0.05);
        state.surfaceDensityKgM3 =
            math.min(maxDensity, state.surfaceDensityKgM3 * (1.0 + surfRate));
      }
      if (state.subDensityKgM3 < maxDensity) {
        final subDestructive = 0.014 *
            math.exp(0.08 * snowT) *
            math.max(0.0, 1.0 - state.subDensityKgM3 / 240.0);
        final subViscous = 2.0e-4 *
            math.min(state.sweMm, 120.0) /
            math.exp(0.021 * state.subDensityKgM3 - 0.08 * snowT);
        final subRate = ((subDestructive + subViscous) *
                wetBoost *
                facetBrake *
                cfg.compactionRateMultiplier)
            .clamp(0.0, 0.05);
        state.subDensityKgM3 =
            math.min(maxDensity, state.subDensityKgM3 * (1.0 + subRate));
      }
    }

    // 8. Transport & frittage par le vent (seuil dynamique + redistribution signée).
    if (cfg.enableWindEffect && state.surfaceLiquidMm < 0.5) {
      final cohesionOffset = state.crustStrengthMm >= cfg.crustThresholdMm
          ? 14.0
          : (state.recentSnowCm >= cfg.recentPowderThresholdCm ? -6.0 : 0.0);
      final effThreshold = (cfg.windThresholdKmh + cohesionOffset).clamp(14.0, 60.0);
      if (localWindKmh > effThreshold) {
        final windIntensity =
            ((localWindKmh - effThreshold) / 45.0).clamp(0.0, 1.0);
        state.windWorked =
            (state.windWorked + windIntensity * 0.14 * windAlign)
                .clamp(0.0, 1.0);
        state.recentSnowCm *=
            (1.0 - 0.18 * windIntensity * windAlign).clamp(0.55, 1.0);
        state.surfaceDensityKgM3 = math.min(
          340.0,
          state.surfaceDensityKgM3 + (310.0 - state.surfaceDensityKgM3).clamp(0.0, 200.0) * 0.04 * windIntensity,
        );

        // Redistribution signée : cos > 0 = versant au vent (érosion), cos < 0 = sous le vent (dépôt).
        if (cfg.enableWindRedistribution && slopeDeg >= 10.0) {
          final mobilisableSwe = math.min(state.sweMm, 25.0);
          final deltaSwe = -signedWindCos * mobilisableSwe * 0.012 * windIntensity;
          if (deltaSwe < 0.0) {
            final eroded = math.min(state.sweMm * 0.25, -deltaSwe);
            final r = eroded / state.sweMm;
            state.sweMm -= eroded;
            state.depthCm *= (1.0 - r);
          } else if (deltaSwe > 0.0 && state.sweMm > 2.0) {
            final deposited = math.min(deltaSwe, 2.5);
            state.sweMm += deposited;
            state.depthCm += deposited / (math.max(180.0, state.surfaceDensityKgM3) / 100.0);
          }
          state.leewardLoadBalance =
              (state.leewardLoadBalance - signedWindCos * windIntensity * 0.15)
                  .clamp(-1.0, 1.0);
        }
      }
    }
  }

  static double _snowFractionFromPhaseTemp(
    double phaseTempC,
    double midpointC,
  ) {
    final x = ((phaseTempC - midpointC) / 0.35).clamp(-12.0, 12.0);
    final s = 1.0 / (1.0 + math.exp(x));
    if (s > 0.99) return 1.0;
    if (s < 0.01) return 0.0;
    return s;
  }

  /// Cosinus signé entre la provenance du vent et l'exposition de la pente :
  /// +1 = face au vent (érosion), -1 = face sous le vent (accumulation / plaques).
  static double _signedWindCosine(double windDirDeg, double aspectDeg) {
    return math.cos((windDirDeg - aspectDeg) * _degToRad);
  }

  static SnowProfile _toProfile(_SlopeState state, SnowAlgorithmConfig cfg) {
    if (state.depthCm < cfg.bareSnowThresholdCm) return SnowProfile.bare;

    final isSupporting = state.isSubsurfaceSupporting;
    final wetThreshSupporting = math.max(cfg.wetLiquidThresholdMm, 2.0);
    final isWet = state.lastSurfaceTempC >= -0.5 &&
        (isSupporting
            ? (state.subLiquidMm > cfg.wetLiquidThresholdMm * 1.15 ||
                state.surfaceLiquidMm > wetThreshSupporting)
            : state.surfaceLiquidMm > cfg.wetLiquidThresholdMm);

    final SnowQuality quality;
    if (isWet) {
      quality = SnowQuality.wet;
    } else if (isSupporting &&
        state.skinLiquidMm >= 0.22 &&
        state.lastSurfaceTempC >= -0.5 &&
        state.recentSnowCm < 5.0) {
      // Moquette de printemps : pellicule 0-4 cm décaillée sur sous-couche 4-25 cm portante.
      quality = SnowQuality.springCorn;
    } else if (isSupporting &&
        state.crustStrengthMm >= cfg.crustThresholdMm &&
        state.skinLiquidMm < 0.20) {
      // Neige dure / gelée portante : pellicule regelée sur sous-couche dense/portante.
      quality = SnowQuality.hardFrozen;
    } else if (state.crustStrengthMm >= cfg.crustThresholdMm) {
      // Croûte de regel cassante : pellicule regelée sur sous-couche non portante.
      quality = SnowQuality.crust;
    } else if (cfg.enableWindEffect &&
        state.windWorked > cfg.windPackedThreshold) {
      quality = SnowQuality.windPacked;
    } else if (state.recentSnowCm >= cfg.recentPowderThresholdCm ||
        (state.recentSnowCm >= 4.0 &&
            state.surfaceDensityKgM3 < cfg.powderMaxDensityKgM3 &&
            state.surfaceLiquidMm < 0.2)) {
      quality = SnowQuality.powder;
    } else {
      quality = SnowQuality.settled;
    }

    return SnowProfile(
      depthCm: state.depthCm,
      sweMm: state.sweMm,
      quality: quality,
      surfaceTempC: state.lastSurfaceTempC,
      liquidWaterMm: state.surfaceLiquidMm,
      recentSnowCm: math.min(state.depthCm, state.recentSnowCm),
    );
  }

  /// Recale les hauteurs simulées sur les ancres opérationnelles `snow_depth(z)`
  /// via régression isotonique PAVA (strictement monotone) et plancher 0.0 (N/S préservé).
  static List<SnowProfile> calibrateAnchors({
    required List<SnowProfile> rawProfiles,
    required List<SnowAnchorPoint> anchors,
    double bareSnowThresholdCm = 5.0,
  }) {
    if (anchors.isEmpty ||
        rawProfiles.length != SnowLookupTable.totalProfiles) {
      return rawProfiles;
    }

    final sorted = pavaMonotonicSmooth(anchors);
    final gentleMeans = List<double>.filled(SnowLookupTable.altitudeCount, 0.0);
    for (var alt = 0; alt < SnowLookupTable.altitudeCount; alt++) {
      var sum = 0.0;
      for (var asp = 0; asp < SnowLookupTable.aspectCount; asp++) {
        sum += rawProfiles[SnowLookupTable.indexOf(alt, asp, 0)].depthCm;
      }
      gentleMeans[alt] = sum / SnowLookupTable.aspectCount;
    }

    final calibrated = List<SnowProfile>.of(rawProfiles, growable: false);
    for (var alt = 0; alt < SnowLookupTable.altitudeCount; alt++) {
      final altM = (SnowLookupTable.minAltitudeM +
              alt * SnowLookupTable.altitudeStepM)
          .toDouble();
      final anchorCm = _anchorDepthAt(
        sorted: sorted,
        altitudeM: altM,
        gentleMeans: gentleMeans,
        altIdx: alt,
      );
      if (anchorCm == null) continue;

      final meanSim = gentleMeans[alt];
      for (var asp = 0; asp < SnowLookupTable.aspectCount; asp++) {
        final aspectDeg = asp * 45.0;
        for (var slp = 0; slp < SnowLookupTable.slopeCount; slp++) {
          final idx = SnowLookupTable.indexOf(alt, asp, slp);
          final raw = rawProfiles[idx];

          final double nextDepth;
          if (meanSim > 1.0) {
            // Plancher 0.0 (face Sud fondue reste déneigée) et plafond 1.35 :
            // une face Nord conserve mieux la neige mais ne reçoit pas 2× plus qu'un plat.
            final mod = (raw.depthCm / meanSim).clamp(0.0, 1.35);
            nextDepth = anchorCm * mod;
          } else if (anchorCm > 2.0) {
            final aspectMod = 1.0 + 0.25 * math.cos(aspectDeg * _degToRad);
            final slopeMod = slp >= 3 ? 0.55 : (slp == 2 ? 0.85 : 1.0);
            nextDepth = anchorCm * aspectMod * slopeMod;
          } else {
            nextDepth = 0.0;
          }

          final sweScale = raw.depthCm > 1.0 ? nextDepth / raw.depthCm : 1.0;
          final nextSwe =
              raw.depthCm > 1.0 ? raw.sweMm * sweScale : nextDepth * 2.5;
          final nextQuality = nextDepth < bareSnowThresholdCm
              ? SnowQuality.bare
              : (raw.quality == SnowQuality.bare
                  ? SnowQuality.settled
                  : raw.quality);

          calibrated[idx] = SnowProfile(
            depthCm: nextDepth,
            sweMm: nextSwe,
            quality: nextQuality,
            surfaceTempC: raw.surfaceTempC,
            liquidWaterMm:
                math.min(raw.liquidWaterMm, math.max(1.5, 0.08 * math.min(nextSwe, 55.0))),
            recentSnowCm: math.min(raw.recentSnowCm, nextDepth),
          );
        }
      }
    }
    return calibrated;
  }

  static double _interpMean(List<double> gentleMeans, double elevationM) {
    final pos = ((elevationM - SnowLookupTable.minAltitudeM) /
            SnowLookupTable.altitudeStepM)
        .clamp(0.0, (SnowLookupTable.altitudeCount - 1).toDouble());
    final lo = pos.floor();
    final hi = (lo + 1).clamp(0, SnowLookupTable.altitudeCount - 1);
    final t = pos - lo;
    return gentleMeans[lo] + (gentleMeans[hi] - gentleMeans[lo]) * t;
  }

  static double? _anchorDepthAt({
    required List<SnowAnchorPoint> sorted,
    required double altitudeM,
    required List<double> gentleMeans,
    required int altIdx,
  }) {
    final first = sorted.first;
    final last = sorted.last;

    if (altitudeM <= first.elevationM) {
      if (first.depthCm <= 1.0) return 0.0;
      final firstSim = _interpMean(gentleMeans, first.elevationM);
      final curSim = gentleMeans[altIdx];
      if (firstSim > 5.0) {
        return first.depthCm * (curSim / firstSim).clamp(0.0, 1.0);
      }
      final drop = (first.elevationM - altitudeM) * 0.14;
      return math.max(0.0, first.depthCm - drop);
    }

    if (altitudeM >= last.elevationM) {
      final refMean = _interpMean(gentleMeans, last.elevationM);
      final curMean = gentleMeans[altIdx];
      final deltaSim = math.max(0.0, curMean - refMean);
      // Formule continue sans discontinuité à 30 cm ni sur-amplification en haute altitude.
      final ratio = ((last.depthCm + 30.0) / (refMean + 30.0)).clamp(0.85, 1.25);
      return last.depthCm + deltaSim * ratio;
    }

    for (var i = 0; i < sorted.length - 1; i++) {
      final a = sorted[i];
      final b = sorted[i + 1];
      if (altitudeM >= a.elevationM && altitudeM <= b.elevationM) {
        final span = b.elevationM - a.elevationM;
        if (span < 1.0) return (a.depthCm + b.depthCm) * 0.5;
        final t = (altitudeM - a.elevationM) / span;
        return a.depthCm + (b.depthCm - a.depthCm) * t;
      }
    }
    return null;
  }

  /// Régression isotonique (Pool Adjacent Violators Algorithm) garantissant
  /// une enveloppe d'ancres strictement non décroissante sans biais vers le haut.
  static List<SnowAnchorPoint> pavaMonotonicSmooth(List<SnowAnchorPoint> raw) {
    final sorted = List<SnowAnchorPoint>.of(raw)
      ..sort((a, b) => a.elevationM.compareTo(b.elevationM));
    if (sorted.length <= 1) return sorted;

    final values = sorted.map((a) => a.depthCm).toList();
    final weights = List<int>.filled(sorted.length, 1, growable: true);
    final starts = List<int>.generate(sorted.length, (i) => i);
    final ends = List<int>.generate(sorted.length, (i) => i);
    var count = sorted.length;

    var i = 0;
    while (i < count - 1) {
      if (values[i] > values[i + 1]) {
        final totalW = weights[i] + weights[i + 1];
        values[i] = (values[i] * weights[i] + values[i + 1] * weights[i + 1]) /
            totalW;
        weights[i] = totalW;
        ends[i] = ends[i + 1];
        values.removeAt(i + 1);
        weights.removeAt(i + 1);
        starts.removeAt(i + 1);
        ends.removeAt(i + 1);
        count--;
        if (i > 0) i--;
      } else {
        i++;
      }
    }

    final result = List<SnowAnchorPoint>.filled(
      sorted.length,
      sorted.first,
      growable: false,
    );
    for (var b = 0; b < count; b++) {
      for (var k = starts[b]; k <= ends[b]; k++) {
        result[k] = SnowAnchorPoint(
          elevationM: sorted[k].elevationM,
          depthCm: values[b],
        );
      }
    }
    return result;
  }

  /// Produit un rapport d'analyse détaillé 100 % cohérent pour un point précis
  /// (même source de vérité entre simulation exacte, recalage et arbre de décision).
  static SnowAnalysisReport analyzePoint(SnowPointAnalysisInput input) {
    final nowUtc = input.targetTimeUtc ?? DateTime.now().toUtc();
    final cfg = input.config;
    final state = _SlopeState();
    final timeline = SnowTimelineTracker();
    final slopeSvf = _skyViewFactor(input.slopeDeg);
    final horizon = input.horizon;
    final svf = horizon != null
        ? math.min(slopeSvf, horizon.skyViewFactor)
        : slopeSvf;
    final holding = _slopeHoldingFactor(input.slopeDeg, cfg);

    var processedHours = 0;
    var lastAirTempC = 0.0;
    var lastPhaseTempC = 0.0;
    var lastLongwaveCoolingC = 0.0;
    var lastOrographic = 1.0;
    SnowAnchorPoint? latestSeriesAnchor;

    // Biais thermique temps réel observé aux balises Nivôse proches (corrige les
    // erreurs modèle autour de 0 °C sur les dernières 24 h).
    final nivoseTempBiasC = _estimateNivoseTempBiasC(
      hours: input.hours,
      anchors: input.anchors,
      nowUtc: nowUtc,
      cfg: cfg,
    );
    final recentWindowStartUtc = nowUtc.subtract(const Duration(hours: 24));

    for (final hour in input.hours) {
      if (hour.timeUtc.isAfter(nowUtc)) break;
      processedHours++;
      final dCm = hour.modelSnowDepthCm;
      if (dCm != null) {
        latestSeriesAnchor = SnowAnchorPoint(
          elevationM: hour.modelElevationM,
          depthCm: dCm,
        );
      }

      final slopeRad = effectiveSlopeRadiationWm2(
        utcTime: hour.timeUtc,
        latDeg: input.lat,
        lngDeg: input.lng,
        slopeDeg: input.slopeDeg,
        aspectDeg: input.aspectDeg,
        directHorizontalWm2: hour.directRadiationWm2,
        diffuseWm2: hour.diffuseRadiationWm2,
        horizon: input.horizon,
      );
      final basePrecipMm = _resolvePrecipMm(hour);
      final baseLapse = _baseLapsePerM(hour, cfg);
      final lapse = _effectiveLapsePerM(hour, cfg, baseLapse);
      var localTempC = _localTempAtAltitude(
        hour: hour,
        altitudeM: input.elevationM,
        lapsePerM: lapse,
        baseLapsePerM: baseLapse,
      );
      if (nivoseTempBiasC != 0.0 && !hour.timeUtc.isBefore(recentWindowStartUtc)) {
        final ageFrac = (hour.timeUtc.difference(recentWindowStartUtc).inMinutes /
                (24.0 * 60.0))
            .clamp(0.0, 1.0);
        localTempC += nivoseTempBiasC * ageFrac;
      }
      final localRh = _effectiveRhPct(hour.relativeHumidityPct, basePrecipMm);
      final orographic =
          _orographicFactor(input.elevationM, hour.modelElevationM, cfg);
      final precipMm = basePrecipMm * orographic;
      final rawPhaseTempC =
          cfg.enableWetBulb ? wetBulbTempC(localTempC, localRh) : localTempC;
      final isoCooling = precipMm > 1.5
          ? math.min(0.8, 0.12 * (precipMm - 1.5))
          : 0.0;
      final phaseTempC = rawPhaseTempC - isoCooling;
      final snowFraction = _snowFractionFromPhaseTemp(
        phaseTempC,
        cfg.rainSnowThresholdC,
      );
      final topoWindFactor = input.horizon?.windExposureFactor ?? 1.0;
      final localWindKmh = _altitudeWindKmh(
            hour.windSpeedKmh,
            input.elevationM,
            hour.modelElevationM,
            wind800hPaKmh: hour.windSpeed800hPaKmh,
          ) *
          topoWindFactor;
      final localGustKmh = _altitudeGustKmh(
        baseGustKmh: hour.windGustsKmh,
        baseWindKmh: hour.windSpeedKmh,
        localWindKmh: localWindKmh,
        topoWindFactor: topoWindFactor,
      );
      final effWindDir = _altitudeWindDirDeg(
        hour.windDirectionDeg,
        input.elevationM,
        windDir800hPaDeg: hour.windDir800hPaDeg,
      );
      final windCos = _signedWindCosine(effWindDir, input.aspectDeg);
      final windDamp = 1.0 / (1.0 + 0.04 * localWindKmh);

      lastAirTempC = localTempC;
      lastPhaseTempC = phaseTempC;
      lastLongwaveCoolingC = cfg.enableLongwaveCooling
          ? (1.0 - hour.effectiveIrCloudPct / 100.0).clamp(0.0, 1.0) *
              cfg.longwaveCoolingC *
              svf *
              windDamp
          : 0.0;
      lastOrographic = orographic;

      final prevDepth = state.depthCm;
      _stepHour(
        state: state,
        hour: hour,
        altitudeM: input.elevationM,
        localTempC: localTempC,
        localRhPct: localRh,
        phaseTempC: phaseTempC,
        snowFraction: snowFraction,
        precipMm: precipMm,
        localWindKmh: localWindKmh,
        slopeDeg: input.slopeDeg,
        skyViewFactor: svf,
        slopeRadWm2: slopeRad,
        signedWindCos: windCos,
        cfg: cfg,
      );

      final freshCmStep = math.max(0.0, state.depthCm - prevDepth) * snowFraction;
      final realWind =
          input.localWindByEpoch[hour.timeUtc.millisecondsSinceEpoch ~/ 1000];
      timeline.recordHour(
        timeUtc: hour.timeUtc,
        depthCm: state.depthCm,
        freshSnowCm: freshCmStep,
        rainMm: precipMm * (1.0 - snowFraction),
        localTempC: localTempC,
        localWindKmh: realWind?.windKmh ?? localWindKmh,
        localGustKmh: realWind?.gustsKmh ?? localGustKmh,
        cloudCoverPct: hour.cloudCoverPct,
        meltFreezeCycles: state.meltFreezeCycles.floor(),
        quality: _toProfile(state, cfg).quality,
        cfg: cfg,
      );
    }

    // Assimilation d'une chute fraîche récente confirmée par balise Nivôse proche
    // (ou <NEIGEFRAICHE> du BERA officiel) si le modèle météo l'a sous-estimée.
    _assimilateNivoseFreshSnow(
      state: state,
      anchors: input.anchors,
      beraFresh24hCm: input.bera?.recentFreshSnow24hCm,
      elevationM: input.elevationM,
      slopeHolding: holding,
      lastAirTempC: lastAirTempC,
    );

    final rawPhysicalDepthCm = state.depthCm;
    final rawProfile = _toProfile(state, cfg);
    final beraAnchors = input.bera?.anchorsForAspect(input.aspectDeg) ??
        const <SnowAnchorPoint>[];
    final effectiveAnchors = <SnowAnchorPoint>[
      if (input.anchors.isNotEmpty)
        ...input.anchors
      else if (beraAnchors.isEmpty && latestSeriesAnchor != null)
        latestSeriesAnchor,
      ...beraAnchors,
    ];
    final calibrationApplied =
        cfg.enableAnchorCalibration && effectiveAnchors.isNotEmpty;

    SnowProfile finalProfile = rawProfile;
    if (calibrationApplied) {
      final table = simulate(
        SnowSimulationInput(
          sectorKey: input.sectorKey,
          centerLat: input.lat,
          centerLng: input.lng,
          hours: input.hours,
          anchors: effectiveAnchors,
          targetTimeUtc: nowUtc,
          config: cfg,
        ),
      );
      final tableProfile = table.lookup(
        elevationM: input.elevationM,
        slopeDeg: input.slopeDeg,
        aspectDeg: input.aspectDeg,
      );
      // Préserve le gain de conservation d'ombre portée DEM lors du recalage PAVA.
      var horizonDepthRatio = 1.0;
      if (horizon != null && rawPhysicalDepthCm > 1.0) {
        final unshadedState = _SlopeState();
        for (final hour in input.hours) {
          if (hour.timeUtc.isAfter(nowUtc)) break;
          final basePrecipMm = _resolvePrecipMm(hour);
          final baseLapse = _baseLapsePerM(hour, cfg);
          final lapse = _effectiveLapsePerM(hour, cfg, baseLapse);
          final localTempC = _localTempAtAltitude(
            hour: hour,
            altitudeM: input.elevationM,
            lapsePerM: lapse,
            baseLapsePerM: baseLapse,
          );
          final localRh = _effectiveRhPct(hour.relativeHumidityPct, basePrecipMm);
          final precipMm = basePrecipMm *
              _orographicFactor(input.elevationM, hour.modelElevationM, cfg);
          final rawPhaseTempC =
              cfg.enableWetBulb ? wetBulbTempC(localTempC, localRh) : localTempC;
          final isoCooling = precipMm > 1.5
              ? math.min(0.8, 0.12 * (precipMm - 1.5))
              : 0.0;
          final phaseTempC = rawPhaseTempC - isoCooling;
          _stepHour(
            state: unshadedState,
            hour: hour,
            altitudeM: input.elevationM,
            localTempC: localTempC,
            localRhPct: localRh,
            phaseTempC: phaseTempC,
            snowFraction:
                _snowFractionFromPhaseTemp(phaseTempC, cfg.rainSnowThresholdC),
            precipMm: precipMm,
            localWindKmh: _altitudeWindKmh(
              hour.windSpeedKmh,
              input.elevationM,
              hour.modelElevationM,
            ),
            slopeDeg: input.slopeDeg,
            skyViewFactor: slopeSvf,
            slopeRadWm2: effectiveSlopeRadiationWm2(
              utcTime: hour.timeUtc,
              latDeg: input.lat,
              lngDeg: input.lng,
              slopeDeg: input.slopeDeg,
              aspectDeg: input.aspectDeg,
              directHorizontalWm2: hour.directRadiationWm2,
              diffuseWm2: hour.diffuseRadiationWm2,
            ),
            signedWindCos:
                _signedWindCosine(hour.windDirectionDeg, input.aspectDeg),
            cfg: cfg,
          );
        }
        if (unshadedState.depthCm > 1.0) {
          horizonDepthRatio =
              (rawPhysicalDepthCm / unshadedState.depthCm).clamp(0.80, 1.20);
        }
      }
      final rawTableDepth = tableProfile.depthCm * horizonDepthRatio;
      // En l'absence de vraie ancre terrain (Nivôse ou BERA), le seul `snow_depth`
      // Open-Meteo (maille 9 km) est moins fiable que la physique pure : blend doux 75/25.
      final hasFieldAnchors = input.anchors.isNotEmpty || beraAnchors.isNotEmpty;
      final calibratedDepth = hasFieldAnchors
          ? rawTableDepth
          : (rawPhysicalDepthCm * 0.75 + rawTableDepth * 0.25);
      final sweScale = rawProfile.depthCm > 1.0
          ? calibratedDepth / rawProfile.depthCm
          : 1.0;
      final calibratedSwe = rawProfile.depthCm > 1.0
          ? rawProfile.sweMm * sweScale
          : calibratedDepth * 2.5;
      finalProfile = SnowProfile(
        depthCm: calibratedDepth,
        sweMm: calibratedSwe,
        quality: calibratedDepth < cfg.bareSnowThresholdCm
            ? SnowQuality.bare
            : (rawProfile.quality == SnowQuality.bare
                ? SnowQuality.settled
                : rawProfile.quality),
        surfaceTempC: rawProfile.surfaceTempC,
        liquidWaterMm: rawProfile.liquidWaterMm,
        recentSnowCm: math.min(rawProfile.recentSnowCm, calibratedDepth),
      );
    }

    final avgDensity = finalProfile.depthCm > 0.5
        ? (finalProfile.sweMm / finalProfile.depthCm) * 100.0
        : 0.0;

    final stratigraphy =
        _buildStratigraphy(state, finalProfile, avgDensity, cfg);
    // Continuité mathématique stricte C0 entre historique recalé et prévisions :
    // `rawPhysicalDepthCm * depthScale + depthOffset == finalProfile.depthCm`
    // même en cas de fort recalage (évite tout saut fantôme Aujourd'hui -> Demain).
    final depthScale = rawPhysicalDepthCm > 1.0
        ? (finalProfile.depthCm / rawPhysicalDepthCm).clamp(0.0, 2.5)
        : 1.0;
    final depthOffset = math.max(
      0.0,
      finalProfile.depthCm - rawPhysicalDepthCm * depthScale,
    );
    final pastEvents = timeline.build(
      finalTimeUtc: nowUtc,
      finalDepthCm: finalProfile.depthCm,
      finalQuality: finalProfile.quality,
      cfg: cfg,
      depthScale: depthScale,
      depthOffset: depthOffset,
    );
    // Synchronise l'état physique avec le manteau calibré à `nowUtc` pour que
    // la fonte/tassement des jours futurs agisse sur la vraie épaisseur calibrée.
    state.depthCm = finalProfile.depthCm;
    state.sweMm = finalProfile.sweMm;
    final todayFutureHourly = <int, SnowHourSnapshot>{};
    final forecastEvents = _simulateForecastDays(
      state: state,
      input: input,
      nowUtc: nowUtc,
      svf: svf,
      cfg: cfg,
      calibratedStartDepthCm: finalProfile.depthCm,
      todayFutureHourly: todayFutureHourly,
    );

    // Fusionne les heures futures d'aujourd'hui (ex. 11h..23h) dans l'événement
    // `currentState` afin que la roue d'heure couvre les 24h même sur Aujourd'hui.
    final mergedPastEvents = List<SnowTimelineEvent>.of(pastEvents);
    if (mergedPastEvents.isNotEmpty && todayFutureHourly.isNotEmpty) {
      final todayEv = mergedPastEvents.first;
      final mergedHourly = <int, SnowHourSnapshot>{
        ...todayEv.hourlySnapshots,
        ...todayFutureHourly,
      };
      mergedPastEvents[0] = SnowTimelineEvent(
        dateUtc: todayEv.dateUtc,
        type: todayEv.type,
        title: todayEv.title,
        reason: todayEv.reason,
        depthBeforeCm: todayEv.depthBeforeCm,
        depthAfterCm: todayEv.depthAfterCm,
        qualityAfter: todayEv.qualityAfter,
        tempC: todayEv.tempC,
        minTempC: todayEv.minTempC,
        maxTempC: todayEv.maxTempC,
        windKmh: todayEv.windKmh,
        windGustsKmh: todayEv.windGustsKmh,
        isForecast: todayEv.isForecast,
        hourlySnapshots: mergedHourly,
      );
    }

    return SnowAnalysisReport(
      lat: input.lat,
      lng: input.lng,
      elevationM: input.elevationM,
      slopeDeg: input.slopeDeg,
      aspectDeg: input.aspectDeg,
      computedAtUtc: nowUtc,
      seasonStartUtc:
          input.hours.isNotEmpty ? input.hours.first.timeUtc : nowUtc,
      weatherHoursCount: processedHours,
      finalProfile: finalProfile,
      rawPhysicalDepthCm: rawPhysicalDepthCm,
      averageDensityKgM3: avgDensity,
      surfaceDensityKgM3: state.surfaceDensityKgM3,
      skinLiquidMm: state.skinLiquidMm,
      subLiquidMm: state.subLiquidMm,
      isSubsurfaceSupporting: state.isSubsurfaceSupporting,
      albedo: state.albedo,
      coldContentMm: state.coldContentMm,
      windWorked: state.windWorked,
      leewardLoadBalance: state.leewardLoadBalance,
      facetIndex: state.facetIndex,
      crustStrengthMm: state.crustStrengthMm,
      hasRefrozenCrust: state.crustStrengthMm >= cfg.crustThresholdMm,
      meltFreezeCycles: state.meltFreezeCycles.floor(),
      totalSnowfallSweMm: state.totalSnowfallSweMm,
      totalRainMm: state.totalRainMm,
      totalThermalMeltMm: state.totalThermalMeltMm,
      totalSolarMeltMm: state.totalSolarMeltMm,
      totalRainMeltMm: state.totalRainMeltMm,
      slopeHoldingFactor: holding,
      orographicFactor: lastOrographic,
      lastAirTempC: lastAirTempC,
      lastPhaseTempC: lastPhaseTempC,
      lastLongwaveCoolingC: lastLongwaveCoolingC,
      anchorCalibrationApplied: calibrationApplied,
      anchorsUsedCount: effectiveAnchors.length,
      nivoseAnchorsCount: input.nivoseAnchorsCount,
      horizon: input.horizon,
      bera: input.bera,
      stratigraphy: stratigraphy,
      timelineEvents: <SnowTimelineEvent>[...forecastEvents, ...mergedPastEvents],
      isOfflinePack: input.isOfflinePack,
      config: cfg,
    );
  }

  /// Prolonge la simulation physique sur les heures futures (J+1 à J+7) en
  /// partant du manteau calibré à `nowUtc`, et retourne les journées de
  /// prévision triées du plus lointain (J+7) au plus proche (J+1).
  static List<SnowTimelineEvent> _simulateForecastDays({
    required _SlopeState state,
    required SnowPointAnalysisInput input,
    required DateTime nowUtc,
    required double svf,
    required SnowAlgorithmConfig cfg,
    required double calibratedStartDepthCm,
    required Map<int, SnowHourSnapshot> todayFutureHourly,
  }) {
    final maxForecastUtc = nowUtc.add(const Duration(days: 8));
    final todayLocal = nowUtc.toLocal();
    final todayKey = '${todayLocal.year}-${todayLocal.month}-${todayLocal.day}';

    String? curKey;
    DateTime? dayDateUtc;
    var dayStartDepthCm = calibratedStartDepthCm;
    var dayMinTempC = double.infinity;
    var dayMaxTempC = double.negativeInfinity;
    var dayMaxWindKmh = 0.0;
    double? dayMaxGustKmh;
    var daySnowfallCm = 0.0;
    var dayRainMm = 0.0;
    var lastDepthCm = calibratedStartDepthCm;
    var lastQuality = _toProfile(state, cfg).quality;
    SnowQuality? dayMiddayQuality;
    var dayHourly = <int, SnowHourSnapshot>{};

    final chronoForecast = <SnowTimelineEvent>[];

    void flushForecastDay() {
      if (curKey == null || curKey == todayKey || dayDateUtc == null) return;
      final delta = lastDepthCm - dayStartDepthCm;
      final isWarmMelt =
          delta <= -1.5 && dayStartDepthCm >= 1.0 && dayMaxTempC > 0.5;
      final SnowTimelineEventType type;
      if (daySnowfallCm >= 1.5) {
        type = SnowTimelineEventType.snowfall;
      } else if (dayRainMm >= 0.5 && dayStartDepthCm >= 1.0) {
        type = SnowTimelineEventType.rainOnSnow;
      } else if (isWarmMelt) {
        type = SnowTimelineEventType.meltCycle;
      } else if (dayMaxWindKmh >= cfg.windThresholdKmh && lastDepthCm >= 1.0) {
        type = SnowTimelineEventType.windEvent;
      } else {
        type = SnowTimelineEventType.qualityShift;
      }

      // Cohérence physique : jamais « Sol nu » si la hauteur calibrée dépasse le
      // seuil d'enneigement, et jamais « Poudre fraîche » lors d'un vrai redoux/pluie.
      final sampleQuality = dayMiddayQuality ?? lastQuality;
      SnowQuality effectiveQuality;
      if (lastDepthCm < cfg.bareSnowThresholdCm) {
        effectiveQuality = SnowQuality.bare;
      } else if (sampleQuality == SnowQuality.bare) {
        effectiveQuality =
            dayMaxTempC > 2.0 ? SnowQuality.wet : SnowQuality.settled;
      } else {
        effectiveQuality = sampleQuality;
      }
      if ((isWarmMelt || type == SnowTimelineEventType.rainOnSnow) &&
          effectiveQuality == SnowQuality.powder) {
        effectiveQuality =
            dayMinTempC < -1.0 ? SnowQuality.crust : SnowQuality.wet;
      }

      chronoForecast.add(
        SnowTimelineEvent(
          dateUtc: dayDateUtc,
          type: type,
          title: type.label,
          reason: '',
          depthBeforeCm: dayStartDepthCm,
          depthAfterCm: lastDepthCm,
          qualityAfter: effectiveQuality,
          tempC: dayMaxTempC.isFinite ? dayMaxTempC : 0.0,
          minTempC: dayMinTempC.isFinite ? dayMinTempC : null,
          maxTempC: dayMaxTempC.isFinite ? dayMaxTempC : null,
          windKmh: dayMaxWindKmh,
          windGustsKmh: dayMaxGustKmh,
          isForecast: true,
          hourlySnapshots: Map<int, SnowHourSnapshot>.of(dayHourly),
        ),
      );
    }

    for (final hour in input.hours) {
      if (!hour.timeUtc.isAfter(nowUtc)) continue;
      if (hour.timeUtc.isAfter(maxForecastUtc)) break;

      final slopeRad = effectiveSlopeRadiationWm2(
        utcTime: hour.timeUtc,
        latDeg: input.lat,
        lngDeg: input.lng,
        slopeDeg: input.slopeDeg,
        aspectDeg: input.aspectDeg,
        directHorizontalWm2: hour.directRadiationWm2,
        diffuseWm2: hour.diffuseRadiationWm2,
        horizon: input.horizon,
      );
      final basePrecipMm = _resolvePrecipMm(hour);
      final baseLapse = _baseLapsePerM(hour, cfg);
      final lapse = _effectiveLapsePerM(hour, cfg, baseLapse);
      final localTempC = _localTempAtAltitude(
        hour: hour,
        altitudeM: input.elevationM,
        lapsePerM: lapse,
        baseLapsePerM: baseLapse,
      );
      final localRh = _effectiveRhPct(hour.relativeHumidityPct, basePrecipMm);
      final orographic =
          _orographicFactor(input.elevationM, hour.modelElevationM, cfg);
      final precipMm = basePrecipMm * orographic;
      final rawPhaseTempC =
          cfg.enableWetBulb ? wetBulbTempC(localTempC, localRh) : localTempC;
      final isoCooling = precipMm > 1.5
          ? math.min(0.8, 0.12 * (precipMm - 1.5))
          : 0.0;
      final phaseTempC = rawPhaseTempC - isoCooling;
      final snowFraction = _snowFractionFromPhaseTemp(
        phaseTempC,
        cfg.rainSnowThresholdC,
      );
      final topoWindFactor = input.horizon?.windExposureFactor ?? 1.0;
      final localWindKmh = _altitudeWindKmh(
            hour.windSpeedKmh,
            input.elevationM,
            hour.modelElevationM,
            wind800hPaKmh: hour.windSpeed800hPaKmh,
          ) *
          topoWindFactor;
      final localGustKmh = _altitudeGustKmh(
        baseGustKmh: hour.windGustsKmh,
        baseWindKmh: hour.windSpeedKmh,
        localWindKmh: localWindKmh,
        topoWindFactor: topoWindFactor,
      );
      final windCos = _signedWindCosine(hour.windDirectionDeg, input.aspectDeg);

      final prevRawDepth = state.depthCm;
      _stepHour(
        state: state,
        hour: hour,
        altitudeM: input.elevationM,
        localTempC: localTempC,
        localRhPct: localRh,
        phaseTempC: phaseTempC,
        snowFraction: snowFraction,
        precipMm: precipMm,
        localWindKmh: localWindKmh,
        slopeDeg: input.slopeDeg,
        skyViewFactor: svf,
        slopeRadWm2: slopeRad,
        signedWindCos: windCos,
        cfg: cfg,
      );

      final calDepth = math.max(0.0, state.depthCm);
      final freshStep = math.max(0.0, state.depthCm - prevRawDepth) * snowFraction;
      final local = hour.timeUtc.toLocal();
      final key = '${local.year}-${local.month}-${local.day}';
      final realWind =
          input.localWindByEpoch[hour.timeUtc.millisecondsSinceEpoch ~/ 1000];
      final displayWindKmh = realWind?.windKmh ?? localWindKmh;
      final displayGustKmh = realWind?.gustsKmh ?? localGustKmh;

      if (key != curKey) {
        flushForecastDay();
        curKey = key;
        dayDateUtc = hour.timeUtc;
        dayStartDepthCm = lastDepthCm;
        dayMinTempC = localTempC;
        dayMaxTempC = localTempC;
        dayMaxWindKmh = displayWindKmh;
        dayMaxGustKmh = displayGustKmh;
        daySnowfallCm = freshStep;
        dayRainMm = precipMm * (1.0 - snowFraction);
        dayMiddayQuality = null;
        dayHourly = <int, SnowHourSnapshot>{};
      } else {
        if (localTempC < dayMinTempC) dayMinTempC = localTempC;
        if (localTempC > dayMaxTempC) dayMaxTempC = localTempC;
        if (displayWindKmh > dayMaxWindKmh) dayMaxWindKmh = displayWindKmh;
        if (displayGustKmh != null &&
            (dayMaxGustKmh == null || displayGustKmh > dayMaxGustKmh)) {
          dayMaxGustKmh = displayGustKmh;
        }
        daySnowfallCm += freshStep;
        dayRainMm += precipMm * (1.0 - snowFraction);
      }
      lastDepthCm = calDepth;
      lastQuality = _toProfile(state, cfg).quality;
      if (local.hour == 12 || (local.hour == 13 && dayMiddayQuality == null)) {
        dayMiddayQuality = lastQuality;
      }
      final hourQuality = calDepth < cfg.bareSnowThresholdCm
          ? SnowQuality.bare
          : (lastQuality == SnowQuality.bare
              ? (localTempC > 2.0 ? SnowQuality.wet : SnowQuality.settled)
              : lastQuality);
      final snap = SnowHourSnapshot(
        hour: local.hour,
        depthCm: calDepth,
        quality: hourQuality,
        tempC: localTempC,
        windKmh: displayWindKmh,
        windGustsKmh: displayGustKmh,
        weather: SnowHourWeather.resolve(
          localHour: local.hour,
          freshSnowCm: freshStep,
          rainMm: precipMm * (1.0 - snowFraction),
          windKmh: displayWindKmh,
          cloudCoverPct: hour.cloudCoverPct,
        ),
      );
      if (key == todayKey) {
        todayFutureHourly[local.hour] = snap;
      } else {
        dayHourly[local.hour] = snap;
      }
    }

    flushForecastDay();
    return chronoForecast.reversed.toList(growable: false);
  }

  static SnowStratigraphySummary _buildStratigraphy(
    _SlopeState state,
    SnowProfile profile,
    double avgDensity,
    SnowAlgorithmConfig cfg,
  ) {
    if (profile.depthCm < cfg.bareSnowThresholdCm) {
      return SnowStratigraphySummary.empty;
    }

    final layers = <SnowStratigraphyLayer>[];
    var remCm = profile.depthCm;

    // 1. Strate de surface (neige récente, plaque à vent ou croûte active).
    if (profile.recentSnowCm >= 2.0) {
      final surfCm = math.min(remCm, profile.recentSnowCm);
      final surfType = state.windWorked > cfg.windPackedThreshold
          ? SnowLayerType.windSlab
          : SnowLayerType.freshPowder;
      layers.add(SnowStratigraphyLayer(
        type: surfType,
        thicknessCm: surfCm,
        densityKgM3: state.surfaceDensityKgM3,
      ));
      remCm -= surfCm;
    } else if (state.crustStrengthMm >= cfg.crustThresholdMm) {
      final crustCm = math.min(remCm, math.max(2.0, state.crustStrengthMm * 1.2));
      layers.add(SnowStratigraphyLayer(
        type: SnowLayerType.refrozenCrust,
        thicknessCm: crustCm,
        densityKgM3: math.max(360.0, state.surfaceDensityKgM3),
      ));
      remCm -= crustCm;
    }

    // 2. Strate intermédiaire enfouie (croûte ou couche fragile persistante).
    final hasBuriedCrust =
        state.buriedCrustMm >= cfg.crustThresholdMm && profile.recentSnowCm >= 3.0;
    final hasBuriedWeak = state.buriedWeakLayerStrength > 0.30 && remCm > 8.0;
    if (hasBuriedCrust && remCm > 4.0) {
      final cCm = math.min(remCm * 0.25, 5.0);
      layers.add(SnowStratigraphyLayer(
        type: SnowLayerType.refrozenCrust,
        thicknessCm: cCm,
        densityKgM3: 390.0,
      ));
      remCm -= cCm;
    }
    if (hasBuriedWeak && remCm > 5.0) {
      final wCm = math.min(remCm * 0.30, 12.0);
      layers.add(SnowStratigraphyLayer(
        type: SnowLayerType.facetedWeakLayer,
        thicknessCm: wCm,
        densityKgM3: 220.0,
      ));
      remCm -= wCm;
    }

    // 3. Fond / cœur du manteau.
    final isDeeplyIsothermal = state.deepWetnessMm >= 8.0;
    if (remCm > 0.5) {
      layers.add(SnowStratigraphyLayer(
        type: isDeeplyIsothermal
            ? SnowLayerType.wetIsothermal
            : SnowLayerType.settledBase,
        thicknessCm: remCm,
        densityKgM3: avgDensity > 50.0 ? avgDensity : 280.0,
      ));
    }

    final String portance;
    if (isDeeplyIsothermal) {
      portance = 'Enfoncement profond (manteau isotherme / humide)';
    } else if (hasBuriedCrust && profile.recentSnowCm < 12.0) {
      portance = 'Poudre fine sur fond dur / croûte enfouie';
    } else if (state.crustStrengthMm >= cfg.crustThresholdMm &&
        state.crustStrengthMm < 2.2 &&
        avgDensity < 260.0) {
      portance = 'Croûte cassante possible (fond peu dense)';
    } else if (avgDensity >= 300.0 || state.meltFreezeCycles >= 3.0) {
      portance = 'Manteau portant';
    } else {
      portance = 'Portance modérée (manteau meuble)';
    }

    return SnowStratigraphySummary(
      layers: layers,
      hasBuriedWeakLayer: hasBuriedWeak,
      hasBuriedCrust: hasBuriedCrust,
      isDeeplyIsothermal: isDeeplyIsothermal,
      skiPortanceLabel: portance,
    );
  }

  static int _dayOfYear(DateTime utcTime) {
    final startOfYear = DateTime.utc(utcTime.year, 1, 1);
    return utcTime.difference(startOfYear).inDays + 1;
  }

  /// Estime le biais thermique temps réel (observé Nivôse − modèle météo, borné à ±4 °C).
  static double _estimateNivoseTempBiasC({
    required List<WeatherHour> hours,
    required List<SnowAnchorPoint> anchors,
    required DateTime nowUtc,
    required SnowAlgorithmConfig cfg,
  }) {
    if (hours.isEmpty || anchors.isEmpty) return 0.0;
    WeatherHour? lastHour;
    for (var i = hours.length - 1; i >= 0; i--) {
      if (!hours[i].timeUtc.isAfter(nowUtc)) {
        lastHour = hours[i];
        break;
      }
    }
    if (lastHour == null) return 0.0;

    final baseLapse = _baseLapsePerM(lastHour, cfg);
    final lapse = _effectiveLapsePerM(lastHour, cfg, baseLapse);
    var biasSum = 0.0;
    var count = 0;
    for (final a in anchors) {
      final obsT = a.airTempC;
      if (obsT == null || !obsT.isFinite) continue;
      final modelT = _localTempAtAltitude(
        hour: lastHour,
        altitudeM: a.elevationM,
        lapsePerM: lapse,
        baseLapsePerM: baseLapse,
      );
      biasSum += (obsT - modelT).clamp(-4.0, 4.0);
      count++;
    }
    return count > 0 ? (biasSum / count).clamp(-4.0, 4.0) : 0.0;
  }

  /// Assimile une chute fraîche 24h confirmée par une balise Nivôse proche
  /// ou par `<NEIGEFRAICHE>` du BERA lorsque le forçage météo l'a sous-estimée.
  static void _assimilateNivoseFreshSnow({
    required _SlopeState state,
    required List<SnowAnchorPoint> anchors,
    double? beraFresh24hCm,
    required double elevationM,
    required double slopeHolding,
    required double lastAirTempC,
  }) {
    if (slopeHolding <= 0.1 || lastAirTempC > 1.0) return;
    double? confirmedDeltaCm;
    var bestDz = double.infinity;
    for (final a in anchors) {
      final delta = a.depthDelta24hCm;
      if (delta == null || delta < 8.0) continue;
      final dz = (a.elevationM - elevationM).abs();
      if (dz <= 500.0 && dz < bestDz) {
        bestDz = dz;
        confirmedDeltaCm = delta;
      }
    }
    if (confirmedDeltaCm == null &&
        beraFresh24hCm != null &&
        beraFresh24hCm >= 8.0 &&
        elevationM >= 1600.0) {
      confirmedDeltaCm = beraFresh24hCm;
    }
    if (confirmedDeltaCm == null) return;
    final confirmedFreshCm = confirmedDeltaCm * slopeHolding;
    if (state.recentSnowCm < confirmedFreshCm * 0.55) {
      final addedCm = confirmedFreshCm - state.recentSnowCm;
      state.recentSnowCm = confirmedFreshCm;
      state.surfaceDensityKgM3 = math.min(state.surfaceDensityKgM3, 130.0);
      state.crustStrengthMm *= math.exp(-addedCm / 8.0);
      state.skinLiquidMm = 0.0;
      state.lastSurfaceTempC = math.min(state.lastSurfaceTempC, lastAirTempC);
    }
  }
}
