// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter_test/flutter_test.dart';
import 'package:cime/enums/snow_quality.dart';
import 'package:cime/models/snow_algorithm_config.dart';
import 'package:cime/models/snow_lookup_table.dart';
import 'package:cime/models/weather_hour.dart';
import 'package:cime/services/snow_algorithm.dart';

WeatherHour _hour(
  DateTime t, {
  double modelElevationM = 1800.0,
  double tempC = -2.0,
  double rhPct = 75.0,
  double precipMm = 0.0,
  double windKmh = 10.0,
  double windDirDeg = 270.0,
  double directWm2 = 0.0,
  double diffuseWm2 = 0.0,
  double cloudPct = 80.0,
}) {
  return WeatherHour(
    timeUtc: t,
    modelElevationM: modelElevationM,
    temperatureC: tempC,
    relativeHumidityPct: rhPct,
    precipitationMm: precipMm,
    rainMm: 0.0,
    snowfallCm: 0.0,
    freezingLevelM: modelElevationM + (tempC / 0.006),
    windSpeedKmh: windKmh,
    windDirectionDeg: windDirDeg,
    directRadiationWm2: directWm2,
    diffuseRadiationWm2: diffuseWm2,
    cloudCoverPct: cloudPct,
  );
}

SnowLookupTable _run(
  List<WeatherHour> hours,
  SnowAlgorithmConfig config, {
  List<SnowAnchorPoint> anchors = const <SnowAnchorPoint>[],
}) {
  return SnowAlgorithm.simulate(
    SnowSimulationInput(
      sectorKey: 'test',
      centerLat: 45.1,
      centerLng: 6.0,
      hours: hours,
      anchors: anchors,
      targetTimeUtc: hours.last.timeUtc,
      config: config,
    ),
  );
}

void main() {
  final t0 = DateTime.utc(2026, 2, 10, 0);

  group('SnowAlgorithmConfig — vérification exhaustive de chaque paramètre', () {
    test('1. Gradient thermique (enableLapseRate, dryLapse, moistLapse)', () {
      // Modèle à 1500m, T = +3.5°C, précipitations : à 2700m il neige si gradient actif,
      // mais il pleut si le gradient thermique est désactivé.
      final precipHours = List<WeatherHour>.generate(
        24,
        (i) => _hour(
          t0.add(Duration(hours: i)),
          modelElevationM: 1500.0,
          tempC: 3.5,
          rhPct: 90.0,
          precipMm: 3.0,
        ),
      );
      final noLapse = _run(
        precipHours,
        const SnowAlgorithmConfig(enableLapseRate: false),
      );
      final lowMoist = _run(
        precipHours,
        const SnowAlgorithmConfig(enableLapseRate: true, moistLapseCPerKm: 3.0),
      );
      final highMoist = _run(
        precipHours,
        const SnowAlgorithmConfig(enableLapseRate: true, moistLapseCPerKm: 8.5),
      );

      final dNoLapse =
          noLapse.lookup(elevationM: 2700, slopeDeg: 15, aspectDeg: 0).depthCm;
      final dLowMoist =
          lowMoist.lookup(elevationM: 2700, slopeDeg: 15, aspectDeg: 0).depthCm;
      final dHighMoist = highMoist
          .lookup(elevationM: 2700, slopeDeg: 15, aspectDeg: 0)
          .depthCm;

      expect(dNoLapse, 0.0);
      expect(dHighMoist, greaterThan(dLowMoist));

      // Air sec : chute de neige puis 24h sèches douces (+8°C à 1500m, ciel clair).
      final dryMeltHours = <WeatherHour>[
        for (var i = 0; i < 12; i++)
          _hour(
            t0.add(Duration(hours: i)),
            modelElevationM: 1500.0,
            tempC: -4.0,
            precipMm: 5.0,
          ),
        for (var i = 12; i < 36; i++)
          _hour(
            t0.add(Duration(hours: i)),
            modelElevationM: 1500.0,
            tempC: 8.0,
            cloudPct: 10.0,
          ),
      ];
      final lowDry = _run(
        dryMeltHours,
        const SnowAlgorithmConfig(dryLapseCPerKm: 3.5),
      );
      final highDry = _run(
        dryMeltHours,
        const SnowAlgorithmConfig(dryLapseCPerKm: 9.5),
      );
      // Un gradient sec plus fort garde l'altitude plus froide -> moins de fonte.
      expect(
        highDry.lookup(elevationM: 2500, slopeDeg: 15, aspectDeg: 0).depthCm,
        greaterThan(
          lowDry.lookup(elevationM: 2500, slopeDeg: 15, aspectDeg: 0).depthCm,
        ),
      );
    });

    test('2. Bulbe humide (enableWetBulb, rainSnowThresholdC)', () {
      // Air sec à +1.5°C, RH 30% : bulbe humide < -1°C (neige) mais T sèche = +1.5°C (pluie).
      final hours = List<WeatherHour>.generate(
        18,
        (i) => _hour(
          t0.add(Duration(hours: i)),
          modelElevationM: 1800.0,
          tempC: 1.5,
          rhPct: 30.0,
          precipMm: 4.0,
        ),
      );
      final withWetBulb = _run(
        hours,
        const SnowAlgorithmConfig(enableWetBulb: true),
      );
      final withoutWetBulb = _run(
        hours,
        const SnowAlgorithmConfig(enableWetBulb: false),
      );
      expect(
        withWetBulb
            .lookup(elevationM: 1800, slopeDeg: 15, aspectDeg: 0)
            .depthCm,
        greaterThan(20.0),
      );
      expect(
        withoutWetBulb
            .lookup(elevationM: 1800, slopeDeg: 15, aspectDeg: 0)
            .depthCm,
        0.0,
      );

      // Seuil pluie/neige plus élevé -> plus de neige à température limite.
      final borderline = List<WeatherHour>.generate(
        18,
        (i) => _hour(
          t0.add(Duration(hours: i)),
          modelElevationM: 1800.0,
          tempC: 0.5,
          rhPct: 95.0,
          precipMm: 4.0,
        ),
      );
      final lowThresh = _run(
        borderline,
        const SnowAlgorithmConfig(rainSnowThresholdC: -1.5),
      );
      final highThresh = _run(
        borderline,
        const SnowAlgorithmConfig(rainSnowThresholdC: 2.0),
      );
      expect(
        highThresh
            .lookup(elevationM: 1800, slopeDeg: 15, aspectDeg: 0)
            .depthCm,
        greaterThan(
          lowThresh
              .lookup(elevationM: 1800, slopeDeg: 15, aspectDeg: 0)
              .depthCm,
        ),
      );
    });

    test('3. Effet orographique (enableOrographic, orographicPctPerKm)', () {
      final hours = List<WeatherHour>.generate(
        20,
        (i) => _hour(
          t0.add(Duration(hours: i)),
          modelElevationM: 1600.0,
          tempC: -4.0,
          precipMm: 3.0,
        ),
      );
      final disabled = _run(
        hours,
        const SnowAlgorithmConfig(enableOrographic: false),
      );
      final highOro = _run(
        hours,
        const SnowAlgorithmConfig(
          enableOrographic: true,
          orographicPctPerKm: 80.0,
        ),
      );
      expect(
        highOro.lookup(elevationM: 2800, slopeDeg: 15, aspectDeg: 0).depthCm,
        greaterThan(
          disabled.lookup(elevationM: 2800, slopeDeg: 15, aspectDeg: 0).depthCm,
        ),
      );
    });

    test('4. Rétention pente raide (enableSlopeHolding, slopeHoldingStartDeg)',
        () {
      final hours = List<WeatherHour>.generate(
        20,
        (i) => _hour(
          t0.add(Duration(hours: i)),
          modelElevationM: 2200.0,
          tempC: -5.0,
          precipMm: 4.0,
        ),
      );
      final noHold = _run(
        hours,
        const SnowAlgorithmConfig(enableSlopeHolding: false),
      );
      final strictHold = _run(
        hours,
        const SnowAlgorithmConfig(
          enableSlopeHolding: true,
          slopeHoldingStartDeg: 25.0,
        ),
      );
      final laxHold = _run(
        hours,
        const SnowAlgorithmConfig(
          enableSlopeHolding: true,
          slopeHoldingStartDeg: 45.0,
        ),
      );

      final dNoHold =
          noHold.lookup(elevationM: 2200, slopeDeg: 45, aspectDeg: 0).depthCm;
      final dLax =
          laxHold.lookup(elevationM: 2200, slopeDeg: 45, aspectDeg: 0).depthCm;
      final dStrict = strictHold
          .lookup(elevationM: 2200, slopeDeg: 45, aspectDeg: 0)
          .depthCm;

      expect(dNoHold, greaterThan(dStrict));
      expect(dLax, greaterThan(dStrict));
    });

    test('5. Effet du vent (enableWindEffect, windThresholdKmh)', () {
      final hours = <WeatherHour>[
        for (var i = 0; i < 6; i++)
          _hour(
            t0.add(Duration(hours: i)),
            modelElevationM: 2400.0,
            tempC: -6.0,
            precipMm: 2.5,
            windKmh: 8.0,
          ),
        for (var i = 6; i < 90; i++)
          _hour(
            t0.add(Duration(hours: i)),
            modelElevationM: 2400.0,
            tempC: -6.0,
            windKmh: 45.0,
            windDirDeg: 0.0,
          ),
      ];
      final windOff = _run(
        hours,
        const SnowAlgorithmConfig(enableWindEffect: false),
      );
      final windLowThresh = _run(
        hours,
        const SnowAlgorithmConfig(
          enableWindEffect: true,
          windThresholdKmh: 20.0,
        ),
      );
      final windHighThresh = _run(
        hours,
        const SnowAlgorithmConfig(
          enableWindEffect: true,
          windThresholdKmh: 50.0,
        ),
      );

      expect(
        windOff.lookup(elevationM: 2400, slopeDeg: 25, aspectDeg: 0).quality,
        SnowQuality.powder,
      );
      expect(
        windLowThresh
            .lookup(elevationM: 2400, slopeDeg: 25, aspectDeg: 0)
            .quality,
        SnowQuality.windPacked,
      );
      expect(
        windHighThresh
            .lookup(elevationM: 2400, slopeDeg: 25, aspectDeg: 0)
            .quality,
        SnowQuality.powder,
      );
    });

    test('6. Tassement du manteau (enableCompaction, compactionRateMultiplier)',
        () {
      final hours = <WeatherHour>[
        for (var i = 0; i < 12; i++)
          _hour(
            t0.add(Duration(hours: i)),
            modelElevationM: 2400.0,
            tempC: -8.0,
            precipMm: 5.0,
          ),
        for (var i = 12; i < 100; i++)
          _hour(
            t0.add(Duration(hours: i)),
            modelElevationM: 2400.0,
            tempC: -4.0,
          ),
      ];
      final noComp = _run(
        hours,
        const SnowAlgorithmConfig(enableCompaction: false),
      );
      final slowComp = _run(
        hours,
        const SnowAlgorithmConfig(
          enableCompaction: true,
          compactionRateMultiplier: 0.25,
        ),
      );
      final fastComp = _run(
        hours,
        const SnowAlgorithmConfig(
          enableCompaction: true,
          compactionRateMultiplier: 2.5,
        ),
      );

      final dNo =
          noComp.lookup(elevationM: 2400, slopeDeg: 15, aspectDeg: 0).depthCm;
      final dSlow =
          slowComp.lookup(elevationM: 2400, slopeDeg: 15, aspectDeg: 0).depthCm;
      final dFast =
          fastComp.lookup(elevationM: 2400, slopeDeg: 15, aspectDeg: 0).depthCm;

      expect(dNo, greaterThan(dSlow));
      expect(dSlow, greaterThan(dFast));
    });

    test('7. Fonte solaire (enableSolarMelt, radiativeMeltFactor)', () {
      final hours = <WeatherHour>[
        for (var i = 0; i < 12; i++)
          _hour(
            t0.add(Duration(hours: i)),
            modelElevationM: 2200.0,
            tempC: -1.5,
            precipMm: 5.0,
          ),
        for (var i = 12; i < 120; i++)
          _hour(
            t0.add(Duration(hours: i)),
            modelElevationM: 2200.0,
            tempC: 1.0,
            directWm2: (i % 24 >= 9 && i % 24 <= 15) ? 780.0 : 0.0,
            diffuseWm2: (i % 24 >= 9 && i % 24 <= 15) ? 140.0 : 0.0,
            cloudPct: 0.0,
          ),
      ];
      final solarOff = _run(
        hours,
        const SnowAlgorithmConfig(
          enableThermalMelt: false,
          enableTurbulentFluxes: false,
          enableSolarMelt: false,
        ),
      );
      final solarLow = _run(
        hours,
        const SnowAlgorithmConfig(
          enableThermalMelt: false,
          enableTurbulentFluxes: false,
          enableSolarMelt: true,
          radiativeMeltFactor: 0.005,
        ),
      );
      final solarHigh = _run(
        hours,
        const SnowAlgorithmConfig(
          enableThermalMelt: false,
          enableTurbulentFluxes: false,
          enableSolarMelt: true,
          radiativeMeltFactor: 0.018,
        ),
      );

      final dOff = solarOff
          .lookup(elevationM: 2200, slopeDeg: 35, aspectDeg: 180)
          .depthCm;
      final dLow = solarLow
          .lookup(elevationM: 2200, slopeDeg: 35, aspectDeg: 180)
          .depthCm;
      final dHigh = solarHigh
          .lookup(elevationM: 2200, slopeDeg: 35, aspectDeg: 180)
          .depthCm;

      expect(dOff, greaterThan(dLow));
      expect(dLow, greaterThan(dHigh));
    });

    test('8. Fonte thermique (enableThermalMelt, thermalMeltFactor)', () {
      final hours = <WeatherHour>[
        for (var i = 0; i < 12; i++)
          _hour(
            t0.add(Duration(hours: i)),
            modelElevationM: 2000.0,
            tempC: -1.5,
            precipMm: 5.0,
          ),
        for (var i = 12; i < 72; i++)
          _hour(
            t0.add(Duration(hours: i)),
            modelElevationM: 2000.0,
            tempC: 6.0,
            cloudPct: 100.0,
          ),
      ];
      final thermOff = _run(
        hours,
        const SnowAlgorithmConfig(
          enableTurbulentFluxes: false,
          enableThermalMelt: false,
        ),
      );
      final thermLow = _run(
        hours,
        const SnowAlgorithmConfig(
          enableTurbulentFluxes: false,
          enableThermalMelt: true,
          thermalMeltFactor: 0.03,
        ),
      );
      final thermHigh = _run(
        hours,
        const SnowAlgorithmConfig(
          enableTurbulentFluxes: false,
          enableThermalMelt: true,
          thermalMeltFactor: 0.15,
        ),
      );

      final dOff =
          thermOff.lookup(elevationM: 2000, slopeDeg: 15, aspectDeg: 0).depthCm;
      final dLow =
          thermLow.lookup(elevationM: 2000, slopeDeg: 15, aspectDeg: 0).depthCm;
      final dHigh = thermHigh
          .lookup(elevationM: 2000, slopeDeg: 15, aspectDeg: 0)
          .depthCm;

      expect(dOff, greaterThan(dLow));
      expect(dLow, greaterThan(dHigh));
    });

    test('9. Fonte par la pluie (enableRainMelt, rainMeltFactor)', () {
      final hours = <WeatherHour>[
        for (var i = 0; i < 12; i++)
          _hour(
            t0.add(Duration(hours: i)),
            modelElevationM: 2000.0,
            tempC: -5.0,
            precipMm: 6.0,
          ),
        for (var i = 12; i < 36; i++)
          _hour(
            t0.add(Duration(hours: i)),
            modelElevationM: 2000.0,
            tempC: 6.0,
            rhPct: 95.0,
            precipMm: 15.0,
            cloudPct: 100.0,
          ),
      ];
      final rainOff = _run(
        hours,
        const SnowAlgorithmConfig(
          enableThermalMelt: false,
          enableRainMelt: false,
        ),
      );
      final rainLow = _run(
        hours,
        const SnowAlgorithmConfig(
          enableThermalMelt: false,
          enableRainMelt: true,
          rainMeltFactor: 0.003,
        ),
      );
      final rainHigh = _run(
        hours,
        const SnowAlgorithmConfig(
          enableThermalMelt: false,
          enableRainMelt: true,
          rainMeltFactor: 0.030,
        ),
      );

      final dOff =
          rainOff.lookup(elevationM: 2000, slopeDeg: 15, aspectDeg: 0).depthCm;
      final dLow =
          rainLow.lookup(elevationM: 2000, slopeDeg: 15, aspectDeg: 0).depthCm;
      final dHigh =
          rainHigh.lookup(elevationM: 2000, slopeDeg: 15, aspectDeg: 0).depthCm;

      expect(dOff, greaterThan(dLow));
      expect(dLow, greaterThan(dHigh));
    });

    test(
        '10. Refroidissement nocturne (enableLongwaveCooling, longwaveCoolingC)',
        () {
      // Neige + humidification par pluie douce puis nuit claire à +0.8°C :
      // sans refroidissement radiatif, T reste > 0 (pas de regel),
      // avec refroidissement radiatif (-4°C), la surface regèle en croûte !
      final hours = <WeatherHour>[
        for (var i = 0; i < 12; i++)
          _hour(
            t0.add(Duration(hours: i)),
            modelElevationM: 2000.0,
            tempC: -5.0,
            precipMm: 5.0,
          ),
        for (var i = 12; i < 16; i++)
          _hour(
            t0.add(Duration(hours: i)),
            modelElevationM: 2000.0,
            tempC: 4.0,
            rhPct: 95.0,
            precipMm: 4.0,
            cloudPct: 100.0,
          ),
        for (var i = 16; i < 36; i++)
          _hour(
            t0.add(Duration(hours: i)),
            modelElevationM: 2000.0,
            tempC: 0.8,
            cloudPct: 0.0,
          ),
      ];
      final lwOff = _run(
        hours,
        const SnowAlgorithmConfig(enableLongwaveCooling: false),
      );
      final lwStrong = _run(
        hours,
        const SnowAlgorithmConfig(
          enableLongwaveCooling: true,
          longwaveCoolingC: 4.0,
        ),
      );

      final pOff = lwOff.lookup(elevationM: 2000, slopeDeg: 15, aspectDeg: 0);
      final pStrong =
          lwStrong.lookup(elevationM: 2000, slopeDeg: 15, aspectDeg: 0);

      expect(pStrong.surfaceTempC, lessThan(pOff.surfaceTempC));
      expect(pStrong.liquidWaterMm, lessThan(pOff.liquidWaterMm));
    });

    test('11. Recalage multi-altitudes (enableAnchorCalibration)', () {
      final hours = List<WeatherHour>.generate(
        10,
        (i) => _hour(
          t0.add(Duration(hours: i)),
          modelElevationM: 2000.0,
          tempC: -5.0,
          precipMm: 2.0,
        ),
      );
      const anchors = <SnowAnchorPoint>[
        SnowAnchorPoint(elevationM: 2000.0, depthCm: 180.0),
      ];
      final calOn = _run(
        hours,
        const SnowAlgorithmConfig(enableAnchorCalibration: true),
        anchors: anchors,
      );
      final calOff = _run(
        hours,
        const SnowAlgorithmConfig(enableAnchorCalibration: false),
        anchors: anchors,
      );

      expect(
        calOn.lookup(elevationM: 2000, slopeDeg: 15, aspectDeg: 0).depthCm,
        closeTo(180.0, 20.0),
      );
      expect(
        calOff.lookup(elevationM: 2000, slopeDeg: 15, aspectDeg: 0).depthCm,
        lessThan(40.0),
      );
    });

    test(
        '12-15. Seuils de classification (bare, wet, windPacked, recentPowder)',
        () {
      // 12. Seuil enneigement minimal (~10 cm de neige).
      final thinSnow = List<WeatherHour>.generate(
        5,
        (i) => _hour(
          t0.add(Duration(hours: i)),
          modelElevationM: 2000.0,
          tempC: -5.0,
          precipMm: 2.0,
        ),
      );
      final bareLow = _run(
        thinSnow,
        const SnowAlgorithmConfig(bareSnowThresholdCm: 3.0),
      );
      final bareHigh = _run(
        thinSnow,
        const SnowAlgorithmConfig(bareSnowThresholdCm: 20.0),
      );
      expect(
        bareLow.lookup(elevationM: 2000, slopeDeg: 15, aspectDeg: 0).quality,
        isNot(SnowQuality.bare),
      );
      expect(
        bareHigh.lookup(elevationM: 2000, slopeDeg: 15, aspectDeg: 0).quality,
        SnowQuality.bare,
      );

      // 13. Seuil neige humide.
      final wetHours = <WeatherHour>[
        for (var i = 0; i < 12; i++)
          _hour(
            t0.add(Duration(hours: i)),
            modelElevationM: 2000.0,
            tempC: -5.0,
            precipMm: 6.0,
          ),
        for (var i = 12; i < 16; i++)
          _hour(
            t0.add(Duration(hours: i)),
            modelElevationM: 2000.0,
            tempC: 5.0,
            rhPct: 95.0,
            precipMm: 2.0,
            cloudPct: 100.0,
          ),
      ];
      final wetStrict = _run(
        wetHours,
        const SnowAlgorithmConfig(wetLiquidThresholdMm: 1.0),
      );
      final wetLax = _run(
        wetHours,
        const SnowAlgorithmConfig(wetLiquidThresholdMm: 6.0),
      );
      expect(
        wetStrict.lookup(elevationM: 2000, slopeDeg: 15, aspectDeg: 0).quality,
        SnowQuality.wet,
      );
      expect(
        wetLax.lookup(elevationM: 2000, slopeDeg: 15, aspectDeg: 0).quality,
        isNot(SnowQuality.wet),
      );

      // 14. Seuil neige ventée (exposition modérée -> windWorked intermédiaire ~0.45).
      final modWindHours = <WeatherHour>[
        for (var i = 0; i < 4; i++)
          _hour(
            t0.add(Duration(hours: i)),
            modelElevationM: 2400.0,
            tempC: -4.0,
            precipMm: 2.0,
          ),
        for (var i = 4; i < 16; i++)
          _hour(
            t0.add(Duration(hours: i)),
            modelElevationM: 2400.0,
            tempC: -4.0,
            windKmh: 36.0,
            windDirDeg: 0.0,
          ),
      ];
      final windStrict = _run(
        modWindHours,
        const SnowAlgorithmConfig(windPackedThreshold: 0.25),
      );
      final windLax = _run(
        modWindHours,
        const SnowAlgorithmConfig(windPackedThreshold: 0.90),
      );
      expect(
        windStrict.lookup(elevationM: 2400, slopeDeg: 25, aspectDeg: 0).quality,
        SnowQuality.windPacked,
      );
      expect(
        windLax.lookup(elevationM: 2400, slopeDeg: 25, aspectDeg: 0).quality,
        isNot(SnowQuality.windPacked),
      );

      // 15. Seuil poudre récente (vieux manteau croûté suivi de ~7 cm de fraîche).
      final crustThenFresh = <WeatherHour>[
        for (var i = 0; i < 6; i++)
          _hour(
            t0.add(Duration(hours: i)),
            modelElevationM: 2000.0,
            tempC: -5.0,
            precipMm: 3.0,
          ),
        for (var i = 6; i < 126; i++)
          _hour(
            t0.add(Duration(hours: i)),
            modelElevationM: 2000.0,
            tempC: -4.0,
          ),
        for (var i = 126; i < 130; i++)
          _hour(
            t0.add(Duration(hours: i)),
            modelElevationM: 2000.0,
            tempC: 4.0,
            rhPct: 95.0,
            precipMm: 3.0,
          ),
        for (var i = 130; i < 154; i++)
          _hour(
            t0.add(Duration(hours: i)),
            modelElevationM: 2000.0,
            tempC: -8.0,
            cloudPct: 0.0,
          ),
        for (var i = 154; i < 157; i++)
          _hour(
            t0.add(Duration(hours: i)),
            modelElevationM: 2000.0,
            tempC: -6.0,
            precipMm: 2.0,
          ),
      ];
      final powderLow = _run(
        crustThenFresh,
        const SnowAlgorithmConfig(recentPowderThresholdCm: 4.0),
      );
      final powderHigh = _run(
        crustThenFresh,
        const SnowAlgorithmConfig(recentPowderThresholdCm: 18.0),
      );
      expect(
        powderLow.lookup(elevationM: 2000, slopeDeg: 15, aspectDeg: 0).quality,
        SnowQuality.powder,
      );
      expect(
        powderHigh.lookup(elevationM: 2000, slopeDeg: 15, aspectDeg: 0).quality,
        SnowQuality.crust,
      );
    });

    test('V3 : redistribution vent (sous le vent > au vent) et neige tassée',
        () {
      // Vent d'Ouest (270°) : versant Ouest (270°) = au vent (érodé),
      // versant Est (90°) = sous le vent (surcharge / plaque).
      final windHours = <WeatherHour>[
        for (var i = 0; i < 10; i++)
          _hour(
            t0.add(Duration(hours: i)),
            modelElevationM: 2400.0,
            tempC: -6.0,
            precipMm: 3.0,
          ),
        for (var i = 10; i < 46; i++)
          _hour(
            t0.add(Duration(hours: i)),
            modelElevationM: 2400.0,
            tempC: -6.0,
            windKmh: 50.0,
            windDirDeg: 270.0,
          ),
      ];
      final table = _run(
        windHours,
        const SnowAlgorithmConfig(enableWindRedistribution: true),
      );
      final windward =
          table.lookup(elevationM: 2400, slopeDeg: 25, aspectDeg: 270);
      final leeward =
          table.lookup(elevationM: 2400, slopeDeg: 25, aspectDeg: 90);
      expect(leeward.depthCm, greaterThan(windward.depthCm));

      // Vieille neige froide sans chute récente -> classée settled (et non powder).
      final oldColdHours = <WeatherHour>[
        for (var i = 0; i < 10; i++)
          _hour(
            t0.add(Duration(hours: i)),
            modelElevationM: 2400.0,
            tempC: -2.0,
            precipMm: 4.0,
          ),
        for (var i = 10; i < 420; i++)
          _hour(
            t0.add(Duration(hours: i)),
            modelElevationM: 2400.0,
            tempC: -3.0,
            windKmh: 8.0,
          ),
      ];
      final oldTable = _run(
        oldColdHours,
        const SnowAlgorithmConfig(powderMaxDensityKgM3: 150.0),
      );
      expect(
        oldTable.lookup(elevationM: 2400, slopeDeg: 15, aspectDeg: 0).quality,
        SnowQuality.settled,
      );
    });

    test('Sérialisation JSON aller-retour conserve exactement tous les champs',
        () {
      const custom = SnowAlgorithmConfig(
        enableLapseRate: false,
        dryLapseCPerKm: 8.1,
        moistLapseCPerKm: 4.2,
        enableWetBulb: false,
        rainSnowThresholdC: 1.4,
        enableOrographic: false,
        orographicPctPerKm: 75.0,
        enableSlopeHolding: false,
        slopeHoldingStartDeg: 40.0,
        enableWindEffect: false,
        windThresholdKmh: 42.0,
        enableCompaction: false,
        compactionRateMultiplier: 1.8,
        enableSolarMelt: false,
        radiativeMeltFactor: 0.012,
        enableThermalMelt: false,
        thermalMeltFactor: 0.11,
        enableRainMelt: false,
        rainMeltFactor: 0.022,
        enableLongwaveCooling: false,
        longwaveCoolingC: 3.8,
        enableAnchorCalibration: false,
        bareSnowThresholdCm: 12.0,
        wetLiquidThresholdMm: 4.5,
        windPackedThreshold: 0.72,
        recentPowderThresholdCm: 14.0,
      );
      final restored = SnowAlgorithmConfig.fromJsonString(custom.toJsonString());
      expect(restored, equals(custom));
    });
  });
}
