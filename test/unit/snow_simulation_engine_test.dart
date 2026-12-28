// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter_test/flutter_test.dart';
import 'package:cime/enums/snow_quality.dart';
import 'package:cime/models/snow_lookup_table.dart';
import 'package:cime/models/weather_hour.dart';
import 'package:cime/services/open_meteo_service.dart';
import 'package:cime/services/snow_simulation_engine.dart';
import 'package:cime/utils/solar_geometry_utils.dart';

void main() {
  group('SolarGeometryUtils', () {
    test('face Sud reçoit plus de rayonnement que face Nord à midi solaire', () {
      final noon = DateTime.utc(2026, 3, 15, 11, 40);
      final southRad = SolarGeometryUtils.effectiveSlopeRadiationWm2(
        utcTime: noon,
        latDeg: 45.9,
        lngDeg: 6.87,
        slopeDeg: 35.0,
        aspectDeg: 180.0,
        directHorizontalWm2: 500.0,
        diffuseWm2: 80.0,
      );
      final northRad = SolarGeometryUtils.effectiveSlopeRadiationWm2(
        utcTime: noon,
        latDeg: 45.9,
        lngDeg: 6.87,
        slopeDeg: 35.0,
        aspectDeg: 0.0,
        directHorizontalWm2: 500.0,
        diffuseWm2: 80.0,
      );

      expect(southRad, greaterThan(northRad * 2.5));
    });
  });

  group('SnowSimulationEngine', () {
    test('accumule plus de poudre en altitude et distingue pluie en vallée', () {
      final start = DateTime.utc(2026, 1, 10, 0);
      final hours = List<WeatherHour>.generate(24, (i) {
        return WeatherHour(
          timeUtc: start.add(Duration(hours: i)),
          temperatureC: -1.0,
          freezingLevelM: 1600.0,
          precipitationMm: 2.5,
          rainMm: 0.0,
          snowfallCm: 2.5,
          directRadiationWm2: 0.0,
          diffuseRadiationWm2: 20.0,
          windSpeedKmh: 10.0,
          windDirectionDeg: 270.0,
          cloudCoverPct: 100.0,
          modelElevationM: 1800.0,
        );
      });

      final table = SnowSimulationEngine.simulate(
        SnowSimulationInput(
          sectorKey: '45.9_6.9',
          centerLat: 45.9,
          centerLng: 6.9,
          hours: hours,
          targetTimeUtc: start.add(const Duration(hours: 24)),
        ),
      );

      expect(table.profiles.length, SnowLookupTable.totalProfiles);

      final high = table.lookup(
        elevationM: 2600.0,
        slopeDeg: 25.0,
        aspectDeg: 0.0,
      );
      final valley = table.lookup(
        elevationM: 1000.0,
        slopeDeg: 10.0,
        aspectDeg: 180.0,
      );

      expect(high.depthCm, greaterThan(40.0));
      expect(high.quality, SnowQuality.powder);
      expect(valley.depthCm, lessThan(5.0));
      expect(valley.quality, SnowQuality.bare);
    });

    test('la face Sud fond plus vite que la face Nord sous fort soleil', () {
      final start = DateTime.utc(2026, 3, 20, 0);
      final hours = <WeatherHour>[
        // 24h de chute froide.
        for (var i = 0; i < 24; i++)
          WeatherHour(
            timeUtc: start.add(Duration(hours: i)),
            temperatureC: -3.0,
            freezingLevelM: 1500.0,
            precipitationMm: 2.0,
            rainMm: 0.0,
            snowfallCm: 2.0,
            directRadiationWm2: 0.0,
            diffuseRadiationWm2: 30.0,
            windSpeedKmh: 8.0,
            windDirectionDeg: 180.0,
            cloudCoverPct: 100.0,
            modelElevationM: 2000.0,
          ),
        // 4 jours ensoleillés doux.
        for (var i = 24; i < 120; i++)
          WeatherHour(
            timeUtc: start.add(Duration(hours: i)),
            temperatureC: (i % 24 >= 9 && i % 24 <= 16) ? 2.5 : -2.5,
            freezingLevelM: (i % 24 >= 9 && i % 24 <= 16) ? 2400.0 : 1600.0,
            precipitationMm: 0.0,
            rainMm: 0.0,
            snowfallCm: 0.0,
            directRadiationWm2: (i % 24 >= 9 && i % 24 <= 16) ? 620.0 : 0.0,
            diffuseRadiationWm2: (i % 24 >= 9 && i % 24 <= 16) ? 90.0 : 0.0,
            windSpeedKmh: 10.0,
            windDirectionDeg: 180.0,
            cloudCoverPct: 5.0,
            modelElevationM: 2000.0,
          ),
      ];

      final table = SnowSimulationEngine.simulate(
        SnowSimulationInput(
          sectorKey: '45.9_6.9',
          centerLat: 45.9,
          centerLng: 6.9,
          hours: hours,
          targetTimeUtc: start.add(const Duration(hours: 120)),
        ),
      );

      final north = table.lookup(
        elevationM: 2200.0,
        slopeDeg: 32.0,
        aspectDeg: 0.0,
      );
      final south = table.lookup(
        elevationM: 2200.0,
        slopeDeg: 32.0,
        aspectDeg: 180.0,
      );

      expect(north.depthCm, greaterThan(south.depthCm));
    });

    test('détecte une neige ventée après un épisode de vent fort', () {
      final start = DateTime.utc(2026, 2, 1, 0);
      final hours = <WeatherHour>[
        for (var i = 0; i < 12; i++)
          WeatherHour(
            timeUtc: start.add(Duration(hours: i)),
            temperatureC: -5.0,
            freezingLevelM: 1200.0,
            precipitationMm: 3.0,
            rainMm: 0.0,
            snowfallCm: 3.0,
            directRadiationWm2: 0.0,
            diffuseRadiationWm2: 10.0,
            windSpeedKmh: 10.0,
            windDirectionDeg: 270.0,
            cloudCoverPct: 100.0,
            modelElevationM: 2000.0,
          ),
        // 5 jours secs très ventés (la fraîche vieillit et se cartonne).
        for (var i = 12; i < 132; i++)
          WeatherHour(
            timeUtc: start.add(Duration(hours: i)),
            temperatureC: -6.0,
            freezingLevelM: 1100.0,
            precipitationMm: 0.0,
            rainMm: 0.0,
            snowfallCm: 0.0,
            directRadiationWm2: 0.0,
            diffuseRadiationWm2: 10.0,
            windSpeedKmh: 65.0,
            windDirectionDeg: 270.0,
            cloudCoverPct: 80.0,
            modelElevationM: 2000.0,
          ),
      ];

      final table = SnowSimulationEngine.simulate(
        SnowSimulationInput(
          sectorKey: '45.9_6.9',
          centerLat: 45.9,
          centerLng: 6.9,
          hours: hours,
          targetTimeUtc: start.add(const Duration(hours: 132)),
        ),
      );

      final westSlope = table.lookup(
        elevationM: 2400.0,
        slopeDeg: 28.0,
        aspectDeg: 270.0,
      );

      expect(westSlope.quality, SnowQuality.windPacked);
    });
  });

  group('OpenMeteoService.parseOpenMeteoJson', () {
    test('parse correctement une réponse Open-Meteo horaire', () {
      const sampleJson = '''
      {
        "elevation": 1950.0,
        "hourly": {
          "time": ["2026-01-15T06:00", "2026-01-15T07:00"],
          "temperature_2m": [-4.5, -4.0],
          "freezing_level_height": [1400.0, 1450.0],
          "precipitation": [1.8, 0.5],
          "rain": [0.0, 0.0],
          "snowfall": [1.8, 0.5],
          "direct_radiation": [0.0, 45.0],
          "diffuse_radiation": [0.0, 20.0],
          "wind_speed_10m": [15.0, 18.0],
          "wind_direction_10m": [270.0, 280.0],
          "cloud_cover": [90.0, 75.0]
        }
      }
      ''';

      final parsed = OpenMeteoService.parseOpenMeteoJson(sampleJson);
      expect(parsed.length, 2);
      expect(parsed.first.modelElevationM, 1950.0);
      expect(parsed.first.freezingLevelM, 1400.0);
      expect(parsed.last.directRadiationWm2, 45.0);
    });

    test('parseSnowAnchorsJson trie les points par altitude croissante', () {
      const batchJson = '''
      [
        {"elevation": 2600.0, "hourly": {"snow_depth": [1.10, 1.15]}},
        {"elevation": 1825.0, "hourly": {"snow_depth": [0.12, 0.14]}},
        {"elevation": 1500.0, "hourly": {"snow_depth": [0.0, 0.0]}}
      ]
      ''';

      final anchors = OpenMeteoService.parseSnowAnchorsJson(batchJson);
      expect(anchors.length, 3);
      expect(anchors.first.elevationM, 1500.0);
      expect(anchors.first.depthCm, 0.0);
      expect(anchors[1].elevationM, 1825.0);
      expect(anchors[1].depthCm, closeTo(14.0, 0.01));
      expect(anchors.last.depthCm, closeTo(115.0, 0.01));
    });
  });

  group('SnowSimulationEngine V2 (bulbe humide & recalage multi-altitudes)', () {
    test('bulbe humide est nettement plus bas en air sec qu\'en air saturé', () {
      final dry = SnowSimulationEngine.wetBulbTempC(2.0, 45.0);
      final humid = SnowSimulationEngine.wetBulbTempC(2.0, 98.0);
      expect(dry, lessThan(-0.5));
      expect(humid, greaterThan(1.5));
    });

    test('recalage sur ancres Alpe d\'Huez préserve le profil vertical et Nord > Sud', () {
      final start = DateTime.utc(2026, 11, 15, 0);
      final hours = <WeatherHour>[
        for (var i = 0; i < 24; i++)
          WeatherHour(
            timeUtc: start.add(Duration(hours: i)),
            temperatureC: -2.0,
            freezingLevelM: 1800.0,
            precipitationMm: 3.0,
            rainMm: 0.0,
            snowfallCm: 3.0,
            directRadiationWm2: 0.0,
            diffuseRadiationWm2: 20.0,
            windSpeedKmh: 10.0,
            windDirectionDeg: 270.0,
            cloudCoverPct: 100.0,
            modelElevationM: 2000.0,
            relativeHumidityPct: 80.0,
          ),
        for (var i = 24; i < 72; i++)
          WeatherHour(
            timeUtc: start.add(Duration(hours: i)),
            temperatureC: (i % 24 >= 10 && i % 24 <= 15) ? 2.0 : -3.0,
            freezingLevelM: 2200.0,
            precipitationMm: 0.0,
            rainMm: 0.0,
            snowfallCm: 0.0,
            directRadiationWm2: (i % 24 >= 10 && i % 24 <= 15) ? 550.0 : 0.0,
            diffuseRadiationWm2: (i % 24 >= 10 && i % 24 <= 15) ? 80.0 : 0.0,
            windSpeedKmh: 8.0,
            windDirectionDeg: 180.0,
            cloudCoverPct: 10.0,
            modelElevationM: 2000.0,
            relativeHumidityPct: 55.0,
          ),
      ];

      final table = SnowSimulationEngine.simulate(
        SnowSimulationInput(
          sectorKey: '45.1_6.1',
          centerLat: 45.1,
          centerLng: 6.1,
          hours: hours,
          anchors: const <SnowAnchorPoint>[
            SnowAnchorPoint(elevationM: 1550.0, depthCm: 0.0),
            SnowAnchorPoint(elevationM: 1828.0, depthCm: 14.0),
            SnowAnchorPoint(elevationM: 2609.0, depthCm: 115.0),
          ],
          targetTimeUtc: start.add(const Duration(hours: 72)),
        ),
      );

      final stationNorth = table.lookup(
        elevationM: 1850.0,
        slopeDeg: 15.0,
        aspectDeg: 0.0,
      );
      final stationSouth = table.lookup(
        elevationM: 1850.0,
        slopeDeg: 30.0,
        aspectDeg: 180.0,
      );
      final high = table.lookup(
        elevationM: 2600.0,
        slopeDeg: 15.0,
        aspectDeg: 0.0,
      );

      expect(stationNorth.depthCm, greaterThan(10.0));
      expect(stationNorth.depthCm, greaterThan(stationSouth.depthCm));
      expect(high.depthCm, inInclusiveRange(95.0, 145.0));
    });

    test('extrapolation haute altitude ne bride pas un glacier quand seule une ancre basse existe', () {
      final start = DateTime.utc(2026, 11, 1, 0);
      final hours = List<WeatherHour>.generate(72, (i) {
        return WeatherHour(
          timeUtc: start.add(Duration(hours: i)),
          temperatureC: 0.5,
          freezingLevelM: 2100.0,
          precipitationMm: 4.0,
          rainMm: 0.0,
          snowfallCm: 4.0,
          directRadiationWm2: 0.0,
          diffuseRadiationWm2: 20.0,
          windSpeedKmh: 12.0,
          windDirectionDeg: 270.0,
          cloudCoverPct: 100.0,
          modelElevationM: 1800.0,
          relativeHumidityPct: 85.0,
        );
      });

      final table = SnowSimulationEngine.simulate(
        SnowSimulationInput(
          sectorKey: '45.00_6.25',
          centerLat: 45.0,
          centerLng: 6.25,
          hours: hours,
          anchors: const <SnowAnchorPoint>[
            SnowAnchorPoint(elevationM: 1800.0, depthCm: 15.0),
          ],
          targetTimeUtc: start.add(const Duration(hours: 72)),
        ),
      );

      final glacier = table.lookup(
        elevationM: 3250.0,
        slopeDeg: 15.0,
        aspectDeg: 0.0,
      );
      expect(glacier.depthCm, greaterThan(120.0));
    });
  });
}
