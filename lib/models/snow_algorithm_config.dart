// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:convert';

/// Configuration complète et sérialisable de l'algorithme d'enneigement V4
/// (niveau de neige & qualité de surface). Chaque module physique peut être
/// activé/désactivé et ajusté indépendamment.
final class SnowAlgorithmConfig {
  const SnowAlgorithmConfig({
    // 1. Atmosphère & Précipitations
    this.enableLapseRate = true,
    this.dryLapseCPerKm = 6.6,
    this.moistLapseCPerKm = 5.8,
    this.useFreezingLevelLapse = true,
    this.enableWetBulb = true,
    this.rainSnowThresholdC = 0.4,
    this.enableOrographic = true,
    this.orographicPctPerKm = 40.0,
    // 2. Relief, Vent & Accumulation
    this.enableSlopeHolding = true,
    this.slopeHoldingStartDeg = 35.0,
    this.slopeHoldingZeroDeg = 65.0,
    this.enableWindEffect = true,
    this.windThresholdKmh = 28.0,
    this.enableWindRedistribution = true,
    this.enableCompaction = true,
    this.compactionRateMultiplier = 1.0,
    // 3. Bilan Énergétique & Fonte
    this.enableSolarMelt = true,
    this.radiativeMeltFactor = 0.0075,
    this.enableThermalMelt = true,
    this.thermalMeltFactor = 0.065,
    this.enableRainMelt = true,
    this.rainMeltFactor = 0.0125,
    this.enableTurbulentFluxes = true,
    this.enableLongwaveCooling = true,
    this.longwaveCoolingC = 2.2,
    this.liquidDrainageTauHours = 4.0,
    // 4. Classification & Recalage
    this.enableAnchorCalibration = true,
    this.bareSnowThresholdCm = 5.0,
    this.wetLiquidThresholdMm = 1.2,
    this.crustThresholdMm = 0.6,
    this.windPackedThreshold = 0.55,
    this.recentPowderThresholdCm = 8.0,
    this.powderMaxDensityKgM3 = 175.0,
  });

  final bool enableLapseRate;
  final double dryLapseCPerKm;
  final double moistLapseCPerKm;
  final bool useFreezingLevelLapse;
  final bool enableWetBulb;
  final double rainSnowThresholdC;
  final bool enableOrographic;
  final double orographicPctPerKm;

  final bool enableSlopeHolding;
  final double slopeHoldingStartDeg;
  final double slopeHoldingZeroDeg;
  final bool enableWindEffect;
  final double windThresholdKmh;
  final bool enableWindRedistribution;
  final bool enableCompaction;
  final double compactionRateMultiplier;

  final bool enableSolarMelt;
  final double radiativeMeltFactor;
  final bool enableThermalMelt;
  final double thermalMeltFactor;
  final bool enableRainMelt;
  final double rainMeltFactor;
  final bool enableTurbulentFluxes;
  final bool enableLongwaveCooling;
  final double longwaveCoolingC;
  final double liquidDrainageTauHours;

  final bool enableAnchorCalibration;
  final double bareSnowThresholdCm;
  final double wetLiquidThresholdMm;
  final double crustThresholdMm;
  final double windPackedThreshold;
  final double recentPowderThresholdCm;
  final double powderMaxDensityKgM3;

  static const SnowAlgorithmConfig defaults = SnowAlgorithmConfig();

  SnowAlgorithmConfig copyWith({
    bool? enableLapseRate,
    double? dryLapseCPerKm,
    double? moistLapseCPerKm,
    bool? useFreezingLevelLapse,
    bool? enableWetBulb,
    double? rainSnowThresholdC,
    bool? enableOrographic,
    double? orographicPctPerKm,
    bool? enableSlopeHolding,
    double? slopeHoldingStartDeg,
    double? slopeHoldingZeroDeg,
    bool? enableWindEffect,
    double? windThresholdKmh,
    bool? enableWindRedistribution,
    bool? enableCompaction,
    double? compactionRateMultiplier,
    bool? enableSolarMelt,
    double? radiativeMeltFactor,
    bool? enableThermalMelt,
    double? thermalMeltFactor,
    bool? enableRainMelt,
    double? rainMeltFactor,
    bool? enableTurbulentFluxes,
    bool? enableLongwaveCooling,
    double? longwaveCoolingC,
    double? liquidDrainageTauHours,
    bool? enableAnchorCalibration,
    double? bareSnowThresholdCm,
    double? wetLiquidThresholdMm,
    double? crustThresholdMm,
    double? windPackedThreshold,
    double? recentPowderThresholdCm,
    double? powderMaxDensityKgM3,
  }) {
    return SnowAlgorithmConfig(
      enableLapseRate: enableLapseRate ?? this.enableLapseRate,
      dryLapseCPerKm: dryLapseCPerKm ?? this.dryLapseCPerKm,
      moistLapseCPerKm: moistLapseCPerKm ?? this.moistLapseCPerKm,
      useFreezingLevelLapse:
          useFreezingLevelLapse ?? this.useFreezingLevelLapse,
      enableWetBulb: enableWetBulb ?? this.enableWetBulb,
      rainSnowThresholdC: rainSnowThresholdC ?? this.rainSnowThresholdC,
      enableOrographic: enableOrographic ?? this.enableOrographic,
      orographicPctPerKm: orographicPctPerKm ?? this.orographicPctPerKm,
      enableSlopeHolding: enableSlopeHolding ?? this.enableSlopeHolding,
      slopeHoldingStartDeg: slopeHoldingStartDeg ?? this.slopeHoldingStartDeg,
      slopeHoldingZeroDeg: slopeHoldingZeroDeg ?? this.slopeHoldingZeroDeg,
      enableWindEffect: enableWindEffect ?? this.enableWindEffect,
      windThresholdKmh: windThresholdKmh ?? this.windThresholdKmh,
      enableWindRedistribution:
          enableWindRedistribution ?? this.enableWindRedistribution,
      enableCompaction: enableCompaction ?? this.enableCompaction,
      compactionRateMultiplier:
          compactionRateMultiplier ?? this.compactionRateMultiplier,
      enableSolarMelt: enableSolarMelt ?? this.enableSolarMelt,
      radiativeMeltFactor: radiativeMeltFactor ?? this.radiativeMeltFactor,
      enableThermalMelt: enableThermalMelt ?? this.enableThermalMelt,
      thermalMeltFactor: thermalMeltFactor ?? this.thermalMeltFactor,
      enableRainMelt: enableRainMelt ?? this.enableRainMelt,
      rainMeltFactor: rainMeltFactor ?? this.rainMeltFactor,
      enableTurbulentFluxes:
          enableTurbulentFluxes ?? this.enableTurbulentFluxes,
      enableLongwaveCooling:
          enableLongwaveCooling ?? this.enableLongwaveCooling,
      longwaveCoolingC: longwaveCoolingC ?? this.longwaveCoolingC,
      liquidDrainageTauHours:
          liquidDrainageTauHours ?? this.liquidDrainageTauHours,
      enableAnchorCalibration:
          enableAnchorCalibration ?? this.enableAnchorCalibration,
      bareSnowThresholdCm: bareSnowThresholdCm ?? this.bareSnowThresholdCm,
      wetLiquidThresholdMm: wetLiquidThresholdMm ?? this.wetLiquidThresholdMm,
      crustThresholdMm: crustThresholdMm ?? this.crustThresholdMm,
      windPackedThreshold: windPackedThreshold ?? this.windPackedThreshold,
      recentPowderThresholdCm:
          recentPowderThresholdCm ?? this.recentPowderThresholdCm,
      powderMaxDensityKgM3: powderMaxDensityKgM3 ?? this.powderMaxDensityKgM3,
    );
  }

  Map<String, Object> toJson() => <String, Object>{
        'enableLapseRate': enableLapseRate,
        'dryLapseCPerKm': dryLapseCPerKm,
        'moistLapseCPerKm': moistLapseCPerKm,
        'useFreezingLevelLapse': useFreezingLevelLapse,
        'enableWetBulb': enableWetBulb,
        'rainSnowThresholdC': rainSnowThresholdC,
        'enableOrographic': enableOrographic,
        'orographicPctPerKm': orographicPctPerKm,
        'enableSlopeHolding': enableSlopeHolding,
        'slopeHoldingStartDeg': slopeHoldingStartDeg,
        'slopeHoldingZeroDeg': slopeHoldingZeroDeg,
        'enableWindEffect': enableWindEffect,
        'windThresholdKmh': windThresholdKmh,
        'enableWindRedistribution': enableWindRedistribution,
        'enableCompaction': enableCompaction,
        'compactionRateMultiplier': compactionRateMultiplier,
        'enableSolarMelt': enableSolarMelt,
        'radiativeMeltFactor': radiativeMeltFactor,
        'enableThermalMelt': enableThermalMelt,
        'thermalMeltFactor': thermalMeltFactor,
        'enableRainMelt': enableRainMelt,
        'rainMeltFactor': rainMeltFactor,
        'enableTurbulentFluxes': enableTurbulentFluxes,
        'enableLongwaveCooling': enableLongwaveCooling,
        'longwaveCoolingC': longwaveCoolingC,
        'liquidDrainageTauHours': liquidDrainageTauHours,
        'enableAnchorCalibration': enableAnchorCalibration,
        'bareSnowThresholdCm': bareSnowThresholdCm,
        'wetLiquidThresholdMm': wetLiquidThresholdMm,
        'crustThresholdMm': crustThresholdMm,
        'windPackedThreshold': windPackedThreshold,
        'recentPowderThresholdCm': recentPowderThresholdCm,
        'powderMaxDensityKgM3': powderMaxDensityKgM3,
      };

  String toJsonString() => jsonEncode(toJson());

  static SnowAlgorithmConfig fromJsonString(String? raw) {
    if (raw == null || raw.isEmpty) return defaults;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return defaults;
      bool b(String k, bool fb) => decoded[k] is bool ? decoded[k] as bool : fb;
      double d(String k, double fb, double min, double max) {
        final v = decoded[k];
        if (v is num) return v.toDouble().clamp(min, max);
        return fb;
      }

      return SnowAlgorithmConfig(
        enableLapseRate: b('enableLapseRate', defaults.enableLapseRate),
        dryLapseCPerKm: d('dryLapseCPerKm', defaults.dryLapseCPerKm, 3.5, 9.5),
        moistLapseCPerKm:
            d('moistLapseCPerKm', defaults.moistLapseCPerKm, 3.0, 8.5),
        useFreezingLevelLapse:
            b('useFreezingLevelLapse', defaults.useFreezingLevelLapse),
        enableWetBulb: b('enableWetBulb', defaults.enableWetBulb),
        rainSnowThresholdC:
            d('rainSnowThresholdC', defaults.rainSnowThresholdC, -2.0, 2.5),
        enableOrographic: b('enableOrographic', defaults.enableOrographic),
        orographicPctPerKm:
            d('orographicPctPerKm', defaults.orographicPctPerKm, 0.0, 100.0),
        enableSlopeHolding:
            b('enableSlopeHolding', defaults.enableSlopeHolding),
        slopeHoldingStartDeg: d(
          'slopeHoldingStartDeg',
          defaults.slopeHoldingStartDeg,
          25.0,
          45.0,
        ),
        slopeHoldingZeroDeg: d(
          'slopeHoldingZeroDeg',
          defaults.slopeHoldingZeroDeg,
          55.0,
          75.0,
        ),
        enableWindEffect: b('enableWindEffect', defaults.enableWindEffect),
        windThresholdKmh:
            d('windThresholdKmh', defaults.windThresholdKmh, 15.0, 55.0),
        enableWindRedistribution:
            b('enableWindRedistribution', defaults.enableWindRedistribution),
        enableCompaction: b('enableCompaction', defaults.enableCompaction),
        compactionRateMultiplier: d(
          'compactionRateMultiplier',
          defaults.compactionRateMultiplier,
          0.25,
          2.5,
        ),
        enableSolarMelt: b('enableSolarMelt', defaults.enableSolarMelt),
        radiativeMeltFactor: d(
          'radiativeMeltFactor',
          defaults.radiativeMeltFactor,
          0.002,
          0.018,
        ),
        enableThermalMelt: b('enableThermalMelt', defaults.enableThermalMelt),
        thermalMeltFactor:
            d('thermalMeltFactor', defaults.thermalMeltFactor, 0.02, 0.15),
        enableRainMelt: b('enableRainMelt', defaults.enableRainMelt),
        rainMeltFactor:
            d('rainMeltFactor', defaults.rainMeltFactor, 0.003, 0.03),
        enableTurbulentFluxes:
            b('enableTurbulentFluxes', defaults.enableTurbulentFluxes),
        enableLongwaveCooling:
            b('enableLongwaveCooling', defaults.enableLongwaveCooling),
        longwaveCoolingC:
            d('longwaveCoolingC', defaults.longwaveCoolingC, 0.5, 5.0),
        liquidDrainageTauHours: d(
          'liquidDrainageTauHours',
          defaults.liquidDrainageTauHours,
          1.0,
          12.0,
        ),
        enableAnchorCalibration:
            b('enableAnchorCalibration', defaults.enableAnchorCalibration),
        bareSnowThresholdCm:
            d('bareSnowThresholdCm', defaults.bareSnowThresholdCm, 1.0, 20.0),
        wetLiquidThresholdMm:
            d('wetLiquidThresholdMm', defaults.wetLiquidThresholdMm, 1.0, 6.0),
        crustThresholdMm:
            d('crustThresholdMm', defaults.crustThresholdMm, 0.2, 2.5),
        windPackedThreshold:
            d('windPackedThreshold', defaults.windPackedThreshold, 0.25, 0.90),
        recentPowderThresholdCm: d(
          'recentPowderThresholdCm',
          defaults.recentPowderThresholdCm,
          3.0,
          20.0,
        ),
        powderMaxDensityKgM3: d(
          'powderMaxDensityKgM3',
          defaults.powderMaxDensityKgM3,
          120.0,
          230.0,
        ),
      );
    } catch (_) {
      return defaults;
    }
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is SnowAlgorithmConfig &&
            other.enableLapseRate == enableLapseRate &&
            other.dryLapseCPerKm == dryLapseCPerKm &&
            other.moistLapseCPerKm == moistLapseCPerKm &&
            other.useFreezingLevelLapse == useFreezingLevelLapse &&
            other.enableWetBulb == enableWetBulb &&
            other.rainSnowThresholdC == rainSnowThresholdC &&
            other.enableOrographic == enableOrographic &&
            other.orographicPctPerKm == orographicPctPerKm &&
            other.enableSlopeHolding == enableSlopeHolding &&
            other.slopeHoldingStartDeg == slopeHoldingStartDeg &&
            other.slopeHoldingZeroDeg == slopeHoldingZeroDeg &&
            other.enableWindEffect == enableWindEffect &&
            other.windThresholdKmh == windThresholdKmh &&
            other.enableWindRedistribution == enableWindRedistribution &&
            other.enableCompaction == enableCompaction &&
            other.compactionRateMultiplier == compactionRateMultiplier &&
            other.enableSolarMelt == enableSolarMelt &&
            other.radiativeMeltFactor == radiativeMeltFactor &&
            other.enableThermalMelt == enableThermalMelt &&
            other.thermalMeltFactor == thermalMeltFactor &&
            other.enableRainMelt == enableRainMelt &&
            other.rainMeltFactor == rainMeltFactor &&
            other.enableTurbulentFluxes == enableTurbulentFluxes &&
            other.enableLongwaveCooling == enableLongwaveCooling &&
            other.longwaveCoolingC == longwaveCoolingC &&
            other.liquidDrainageTauHours == liquidDrainageTauHours &&
            other.enableAnchorCalibration == enableAnchorCalibration &&
            other.bareSnowThresholdCm == bareSnowThresholdCm &&
            other.wetLiquidThresholdMm == wetLiquidThresholdMm &&
            other.crustThresholdMm == crustThresholdMm &&
            other.windPackedThreshold == windPackedThreshold &&
            other.recentPowderThresholdCm == recentPowderThresholdCm &&
            other.powderMaxDensityKgM3 == powderMaxDensityKgM3);
  }

  @override
  int get hashCode => Object.hashAll(<Object>[
        enableLapseRate,
        dryLapseCPerKm,
        moistLapseCPerKm,
        useFreezingLevelLapse,
        enableWetBulb,
        rainSnowThresholdC,
        enableOrographic,
        orographicPctPerKm,
        enableSlopeHolding,
        slopeHoldingStartDeg,
        slopeHoldingZeroDeg,
        enableWindEffect,
        windThresholdKmh,
        enableWindRedistribution,
        enableCompaction,
        compactionRateMultiplier,
        enableSolarMelt,
        radiativeMeltFactor,
        enableThermalMelt,
        thermalMeltFactor,
        enableRainMelt,
        rainMeltFactor,
        enableTurbulentFluxes,
        enableLongwaveCooling,
        longwaveCoolingC,
        liquidDrainageTauHours,
        enableAnchorCalibration,
        bareSnowThresholdCm,
        wetLiquidThresholdMm,
        crustThresholdMm,
        windPackedThreshold,
        recentPowderThresholdCm,
        powderMaxDensityKgM3,
      ]);
}
