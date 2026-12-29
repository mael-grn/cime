// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:cime/models/elevation_point.dart';
import 'package:cime/models/ski_feature.dart';
import 'package:cime/models/track.dart';
import 'package:cime/services/ski_resort_service.dart';
import 'package:cime/utils/ski_resort_utils.dart';

SkiResortIndex _buildIndex(List<SkiPiste> pistes) {
  final byCell = <int, List<SkiPiste>>{};
  for (final p in pistes) {
    for (final pt in p.points) {
      final latI = (pt.latitude / SkiResortIndex.cellSizeDeg).floor();
      final lonI = (pt.longitude / SkiResortIndex.cellSizeDeg).floor();
      final key = SkiResortIndex.cellKey(latI, lonI);
      (byCell[key] ??= <SkiPiste>[]).add(p);
    }
  }
  return SkiResortIndex(
    pistesByCell: byCell,
    liftsByCell: const <int, List<SkiLift>>{},
  );
}

void main() {
  group('SkiResortUtils.isSkiResortTrack', () {
    test('detects station by placeType', () {
      final track = Track(
        id: 't1',
        name: 'Petite Station Locale',
        massif: 'Petite Station Locale',
        isPoint: true,
        placeType: 'Station',
        createdAt: DateTime(2026),
        points: const <ElevationPoint>[
          ElevationPoint(lat: 44.0, lng: 6.0),
        ],
      );
      expect(SkiResortUtils.isSkiResortTrack(track), isTrue);
    });

    test('detects station by FrenchSkiResorts name or proximity', () {
      final byName = Track(
        id: 't2',
        name: 'Val Thorens',
        massif: 'Val Thorens',
        isPoint: true,
        createdAt: DateTime(2026),
        points: const <ElevationPoint>[
          ElevationPoint(lat: 45.2979, lng: 6.5800),
        ],
      );
      final byProximity = Track(
        id: 't3',
        name: 'Point proche station',
        massif: 'Point proche station',
        isPoint: true,
        createdAt: DateTime(2026),
        points: const <ElevationPoint>[
          ElevationPoint(lat: 45.2985, lng: 6.5810),
        ],
      );
      expect(SkiResortUtils.isSkiResortTrack(byName), isTrue);
      expect(SkiResortUtils.isSkiResortTrack(byProximity), isTrue);
    });

    test('returns false for regular non-station points and GPX tracks', () {
      final summitPoint = Track(
        id: 't4',
        name: 'Pic Random',
        massif: 'Pic Random',
        isPoint: true,
        placeType: 'Sommet',
        createdAt: DateTime(2026),
        points: const <ElevationPoint>[
          ElevationPoint(lat: 43.0, lng: 2.0),
        ],
      );
      final gpxTrack = Track(
        id: 't5',
        name: 'Val Thorens',
        massif: 'Val Thorens',
        isPoint: false,
        createdAt: DateTime(2026),
        points: const <ElevationPoint>[
          ElevationPoint(lat: 45.2979, lng: 6.5800),
          ElevationPoint(lat: 45.3050, lng: 6.5900),
        ],
      );
      expect(SkiResortUtils.isSkiResortTrack(summitPoint), isFalse);
      expect(SkiResortUtils.isSkiResortTrack(gpxTrack), isFalse);
    });
  });

  group('SkiResortUtils.extractStationSnowSamples', () {
    test('extracts Bas (station heart), Milieu (mid-elev piste), Sommet (highest piste)', () {
      const stationLat = 45.3000;
      const stationLng = 6.5800;

      final index = _buildIndex(<SkiPiste>[
        // Lower piste near village
        const SkiPiste(
          id: 1,
          name: 'Verte Village',
          difficulty: SkiPisteDifficulty.novice,
          points: <LatLng>[
            LatLng(45.3010, 6.5810),
            LatLng(45.3050, 6.5850),
          ],
          startElevM: 2300.0,
          endElevM: 2450.0,
        ),
        // Mid-mountain piste near (2300 + 3200) / 2 = 2750 m
        const SkiPiste(
          id: 2,
          name: 'Bleue Milieu',
          difficulty: SkiPisteDifficulty.easy,
          points: <LatLng>[
            LatLng(45.3100, 6.5900),
            LatLng(45.3150, 6.5950),
          ],
          startElevM: 2740.0,
          endElevM: 2900.0,
        ),
        // Highest piste of the resort
        const SkiPiste(
          id: 3,
          name: 'Noire Sommet',
          difficulty: SkiPisteDifficulty.advanced,
          points: <LatLng>[
            LatLng(45.3200, 6.6000),
            LatLng(45.3250, 6.6050),
          ],
          startElevM: 3200.0,
          endElevM: 2850.0,
        ),
        // Far away piste (> 7 km) that should be ignored
        const SkiPiste(
          id: 4,
          name: 'Lointaine',
          difficulty: SkiPisteDifficulty.advanced,
          points: <LatLng>[
            LatLng(45.4500, 6.7500),
            LatLng(45.4600, 6.7600),
          ],
          startElevM: 3800.0,
          endElevM: 3500.0,
        ),
        // Unknown difficulty piste should be ignored
        const SkiPiste(
          id: 5,
          name: 'Inconnue',
          difficulty: SkiPisteDifficulty.unknown,
          points: <LatLng>[
            LatLng(45.3050, 6.5850),
            LatLng(45.3060, 6.5860),
          ],
          startElevM: 3500.0,
          endElevM: 3400.0,
        ),
      ]);

      final samples = SkiResortUtils.extractStationSnowSamples(
        index: index,
        stationLat: stationLat,
        stationLng: stationLng,
        stationElevM: 2300.0,
      );

      expect(samples, hasLength(3));
      expect(samples[0].label, 'Bas');
      expect(samples[0].lat, stationLat);
      expect(samples[0].lng, stationLng);

      expect(samples[1].label, 'Milieu');
      expect(samples[1].lat, 45.3100);
      expect(samples[1].lng, 6.5900);

      expect(samples[2].label, 'Sommet');
      expect(samples[2].lat, 45.3200);
      expect(samples[2].lng, 6.6000);
    });

    test('returns empty list when index is empty or no pistes in radius', () {
      expect(
        SkiResortUtils.extractStationSnowSamples(
          index: SkiResortIndex.empty,
          stationLat: 45.3,
          stationLng: 6.58,
        ),
        isEmpty,
      );
    });
  });
}
