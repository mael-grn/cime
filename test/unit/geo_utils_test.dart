// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter_test/flutter_test.dart';
import 'package:cime/models/elevation_point.dart';
import 'package:cime/utils/geo_utils.dart';

void main() {
  group('GeoUtils', () {
    test('calcule correctement la distance Haversine', () {
      final distance = GeoUtils.distanceMeters(45.9237, 6.8694, 45.9337, 6.8694);
      expect(distance, closeTo(1111.9, 5.0));
    });

    test('calcule le dénivelé positif et négatif cumulé', () {
      const points = <ElevationPoint>[
        ElevationPoint(lat: 45.92, lng: 6.87, elevationM: 1000),
        ElevationPoint(lat: 45.93, lng: 6.87, elevationM: 1450),
        ElevationPoint(lat: 45.94, lng: 6.87, elevationM: 1300),
        ElevationPoint(lat: 45.95, lng: 6.87, elevationM: 1800),
      ];

      final stats = GeoUtils.computeStats(points);
      expect(stats.elevationGainMeters, 950);
      expect(stats.elevationLossMeters, 150);
      expect(stats.distanceMeters, greaterThan(3000));
    });

    test('convertit lat/lng en coordonnées tuile Web Mercator', () {
      final tile = GeoUtils.latLngToTile(45.9237, 6.8694, 13);
      expect(tile.z, 13);
      expect(tile.x, 4252);
      expect(tile.y, 2916);
    });

    test('formate distance, dénivelé et octets', () {
      expect(GeoUtils.formatDistance(750), '750 m');
      expect(GeoUtils.formatDistance(7400), '7.4 km');
      expect(GeoUtils.formatElevation(1180.4), '+1180 m');
      expect(GeoUtils.formatBytes(512 * 1024), '512 Ko');
      expect(GeoUtils.formatBytes(3 * 1024 * 1024), '3.0 Mo');
    });
  });
}
