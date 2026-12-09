import 'dart:math' as math;
import 'package:cime/enums/snow_quality.dart';
import 'package:cime/models/snow_lookup_table.dart';
import 'package:cime/models/snow_profile.dart';
import 'package:cime/models/weather_hour.dart';
import 'package:cime/utils/snow_anchor_calibrator.dart';
import 'package:cime/utils/solar_geometry_utils.dart';

/// Paramètres sérialisables envoyés à l'Isolate de simulation.
final class SnowSimulationInput {
  const SnowSimulationInput({
    required this.sectorKey,
    required this.centerLat,
    required this.centerLng,
    required this.hours,
    this.anchors = const <SnowAnchorPoint>[],
    this.targetTimeUtc,
  });

  final String sectorKey;
  final double centerLat;
  final double centerLng;
  final List<WeatherHour> hours;
  final List<SnowAnchorPoint> anchors;
  final DateTime? targetTimeUtc;
}

final class _SlopeState {
  double sweMm = 0.0;
  double depthCm = 0.0;
  double albedo = 0.82;
  double coldContentMm = 0.0;
  double recentSnowCm = 0.0;
  double surfaceLiquidMm = 0.0;
  double windWorked = 0.0;
  double lastSurfaceTempC = 0.0;
  bool hasRefrozenCrust = false;
  int meltFreezeCycles = 0;
  bool wasWetLastStep = false;
}

/// Moteur physique saisonnier V2 (Pellicciotti ETI + bulbe humide + bilan de surface
/// + recalage optionnel sur profil multi-altitudes `snow_depth`).
abstract final class SnowSimulationEngine {
  static const double _moistLapsePerM = 0.0058;
  static const double _dryLapsePerM = 0.0066;
  static const double _thermalMeltFactor = 0.065; // Pellicciotti ETI mm/(h·°C)
  static const double _radiativeMeltFactor = 0.0075; // Pellicciotti ETI mm·m²/(W·h)
  static const double _rainMeltFactor = 0.0125;

  /// Simule les 408 pentes virtuelles sur toute la série horaire (exécutable via `compute`).
  static SnowLookupTable simulate(SnowSimulationInput input) {
    final nowUtc = input.targetTimeUtc ?? DateTime.now().toUtc();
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

      // 1. Rayonnement solaire par (exposition, pente), indépendant de l'altitude.
      for (var asp = 0; asp < SnowLookupTable.aspectCount; asp++) {
        final aspectDeg = asp * 45.0;
        for (var slp = 0; slp < SnowLookupTable.slopeCount; slp++) {
          final slopeDeg = SnowLookupTable.slopeClassesDeg[slp];
          radBuffer[asp * SnowLookupTable.slopeCount + slp] =
              SolarGeometryUtils.effectiveSlopeRadiationWm2(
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

      // 2. Mise à jour horaire des 408 pentes virtuelles.
      final lapse = (hour.precipitationMm > 0.1 || hour.cloudCoverPct > 75.0)
          ? _moistLapsePerM
          : _dryLapsePerM;
      final basePrecipMm = hour.precipitationMm > 0
          ? hour.precipitationMm
          : hour.snowfallCm;

      for (var alt = 0; alt < SnowLookupTable.altitudeCount; alt++) {
        final altitudeM =
            (SnowLookupTable.minAltitudeM + alt * SnowLookupTable.altitudeStepM)
                .toDouble();
        final localTempC =
            hour.temperatureC + (hour.modelElevationM - altitudeM) * lapse;
        final wetBulbC = wetBulbTempC(localTempC, hour.relativeHumidityPct);
        final snowFraction = _snowFractionFromWetBulb(wetBulbC);
        final orographic =
            (1.0 + (altitudeM - hour.modelElevationM) * 0.0004).clamp(0.55, 1.6);
        final precipMm = basePrecipMm * orographic;

        for (var asp = 0; asp < SnowLookupTable.aspectCount; asp++) {
          final aspectDeg = asp * 45.0;
          final windAlign = _windAlignment(hour.windDirectionDeg, aspectDeg);

          for (var slp = 0; slp < SnowLookupTable.slopeCount; slp++) {
            final slopeDeg = SnowLookupTable.slopeClassesDeg[slp];
            final slopeRad = radBuffer[asp * SnowLookupTable.slopeCount + slp];
            final state = states[SnowLookupTable.indexOf(alt, asp, slp)];

            _stepHour(
              state: state,
              hour: hour,
              localTempC: localTempC,
              snowFraction: snowFraction,
              precipMm: precipMm,
              slopeDeg: slopeDeg,
              slopeRadWm2: slopeRad,
              windAlignment: windAlign,
            );
          }
        }
      }
    }

    final rawProfiles = List<SnowProfile>.generate(
      SnowLookupTable.totalProfiles,
      (i) => _toProfile(states[i]),
      growable: false,
    );

    final effectiveAnchors = <SnowAnchorPoint>[
      ...input.anchors,
      ?latestSeriesAnchor,
    ];
    final calibratedProfiles = SnowAnchorCalibrator.calibrate(
      rawProfiles: rawProfiles,
      anchors: effectiveAnchors,
    );

    return SnowLookupTable(
      sectorKey: input.sectorKey,
      centerLat: input.centerLat,
      centerLng: input.centerLng,
      computedAtUtc: nowUtc,
      seasonStartUtc: input.hours.first.timeUtc,
      weatherHoursCount: processedHours,
      profiles: calibratedProfiles,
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

  static void _stepHour({
    required _SlopeState state,
    required WeatherHour hour,
    required double localTempC,
    required double snowFraction,
    required double precipMm,
    required double slopeDeg,
    required double slopeRadWm2,
    required double windAlignment,
  }) {
    final holding = slopeDeg <= 35.0
        ? 1.0
        : (1.0 - (slopeDeg - 35.0) * 0.025).clamp(0.3, 1.0);

    final snowSweMm = precipMm * snowFraction * holding;
    final rainMm = precipMm * (1.0 - snowFraction);

    state.recentSnowCm *= 0.988;
    if (snowSweMm > 0.01) {
      final freshDensity = (68.0 +
              5.5 * math.max(0.0, localTempC + 10.0) +
              1.4 * hour.windSpeedKmh)
          .clamp(65.0, 220.0);
      final freshCm = snowSweMm / (freshDensity / 100.0);
      state.sweMm += snowSweMm;
      state.depthCm += freshCm;
      state.recentSnowCm += freshCm;

      if (snowSweMm > 1.0) {
        state.albedo = (state.albedo + snowSweMm * 0.05).clamp(0.48, 0.86);
        state.windWorked = (state.windWorked - freshCm * 0.05).clamp(0.0, 1.0);
        if (state.recentSnowCm >= 8.0) {
          state.hasRefrozenCrust = false;
        }
      }
    }

    if (state.sweMm <= 0.1) {
      state.sweMm = 0.0;
      state.depthCm = 0.0;
      state.coldContentMm = 0.0;
      state.surfaceLiquidMm = 0.0;
      state.recentSnowCm = 0.0;
      state.hasRefrozenCrust = false;
      state.windWorked = 0.0;
      state.meltFreezeCycles = 0;
      state.lastSurfaceTempC = localTempC;
      return;
    }

    // Refroidissement radiatif grandes longueurs d'onde par ciel clair (nuit / ombre).
    final lwCooling =
        slopeRadWm2 < 120.0 ? (1.0 - hour.cloudCoverPct / 100.0) * 2.2 : 0.0;
    final effectiveTempC = localTempC - lwCooling;

    if (effectiveTempC < 0.0 && slopeRadWm2 < 80.0) {
      // Regel de l'eau liquide retenue puis accumulation de contenu en froid de surface.
      final freezeCap = -0.05 * effectiveTempC;
      if (state.surfaceLiquidMm > 0.05) {
        final refrozen = math.min(state.surfaceLiquidMm, freezeCap);
        state.surfaceLiquidMm -= refrozen;
        state.sweMm += refrozen;
        state.hasRefrozenCrust = true;
        if (state.wasWetLastStep) {
          state.meltFreezeCycles = (state.meltFreezeCycles + 1).clamp(0, 20);
          state.wasWetLastStep = false;
        }
      } else {
        state.coldContentMm =
            math.min(2.5, state.coldContentMm + freezeCap);
      }
      state.albedo = math.max(0.58, state.albedo - 0.0003);
      state.lastSurfaceTempC = effectiveTempC;
    } else {
      final tempMelt = _thermalMeltFactor * math.max(0.0, effectiveTempC);
      final radMelt = slopeRadWm2 > 20.0
          ? _radiativeMeltFactor *
              (1.0 - state.albedo) *
              slopeRadWm2 *
              ((localTempC + 3.0) / 5.0).clamp(0.0, 1.0)
          : 0.0;
      final rainMelt = _rainMeltFactor * rainMm * math.max(0.0, localTempC);
      var energyMm = tempMelt + radMelt + rainMelt;

      if (state.coldContentMm > 0.0 && energyMm > 0.0) {
        final used = math.min(state.coldContentMm, energyMm);
        state.coldContentMm -= used;
        energyMm -= used;
      }

      if (energyMm > 0.0) {
        final melted = math.min(state.sweMm, energyMm);
        final ratio = melted / state.sweMm;
        state.sweMm -= melted;
        state.depthCm *= (1.0 - ratio);
        final maxLiq = math.max(1.5, 0.06 * state.sweMm);
        state.surfaceLiquidMm =
            math.min(maxLiq, state.surfaceLiquidMm + melted + rainMm);
        state.albedo = math.max(0.48, state.albedo - 0.002);
        state.wasWetLastStep = true;
      } else if (rainMm > 0.2) {
        final maxLiq = math.max(1.5, 0.06 * state.sweMm);
        state.surfaceLiquidMm =
            math.min(maxLiq, state.surfaceLiquidMm + rainMm);
        state.wasWetLastStep = true;
      }
      state.lastSurfaceTempC = math.min(0.0, effectiveTempC);
    }

    // Tassement progressif du manteau neigeux.
    if (state.depthCm > 0.5 && state.sweMm > 0.1) {
      final curDensity = (state.sweMm / state.depthCm) * 100.0;
      final targetDensity = state.meltFreezeCycles >= 2 ? 380.0 : 300.0;
      if (curDensity < targetDensity) {
        final rate = localTempC > -1.0 ? 0.0012 : 0.0005;
        final nextDensity = curDensity + (targetDensity - curDensity) * rate;
        state.depthCm = state.sweMm / (nextDensity / 100.0);
      }
    }

    if (hour.windSpeedKmh > 28.0 && state.surfaceLiquidMm < 0.5) {
      final windIntensity = ((hour.windSpeedKmh - 28.0) / 45.0).clamp(0.0, 1.0);
      state.windWorked =
          (state.windWorked + windIntensity * 0.14 * windAlignment)
              .clamp(0.0, 1.0);
    }
  }

  static double _snowFractionFromWetBulb(double wetBulbC) {
    if (wetBulbC <= -0.5) return 1.0;
    if (wetBulbC >= 1.0) return 0.0;
    return (1.0 - wetBulbC) / 1.5;
  }

  static double _windAlignment(double windDirDeg, double aspectDeg) {
    final diffRad = ((windDirDeg - aspectDeg) * math.pi) / 180.0;
    return 0.55 + 0.45 * math.cos(diffRad).abs();
  }

  static SnowProfile _toProfile(_SlopeState state) {
    if (state.depthCm < 5.0) return SnowProfile.bare;

    final SnowQuality quality;
    if (state.surfaceLiquidMm > 3.0) {
      quality = SnowQuality.wet;
    } else if (state.meltFreezeCycles >= 2 && state.surfaceLiquidMm >= 0.4) {
      quality = SnowQuality.springCorn;
    } else if (state.hasRefrozenCrust && state.recentSnowCm < 8.0) {
      quality = SnowQuality.crust;
    } else if (state.windWorked > 0.55 && state.recentSnowCm < 10.0) {
      quality = SnowQuality.windPacked;
    } else {
      quality = SnowQuality.powder;
    }

    return SnowProfile(
      depthCm: state.depthCm,
      sweMm: state.sweMm,
      quality: quality,
      surfaceTempC: state.lastSurfaceTempC,
      liquidWaterMm: state.surfaceLiquidMm,
      recentSnowCm: state.recentSnowCm,
    );
  }
}
