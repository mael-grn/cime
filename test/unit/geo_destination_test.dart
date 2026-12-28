// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter_test/flutter_test.dart';
import 'package:cime/utils/geo_utils.dart';

void main() {
  test('GeoUtils.destinationPoint projects north at expected distance', () {
    const startLat = 45.9237;
    const startLng = 6.8694;
    const targetMeters = 1000.0;

    final dest = GeoUtils.destinationPoint(
      lat: startLat,
      lng: startLng,
      bearingDeg: 0.0,
      distanceMeters: targetMeters,
    );

    expect(dest.lat, greaterThan(startLat));
    expect((dest.lng - startLng).abs(), lessThan(1e-6));
    final actualDist = GeoUtils.distanceMeters(
      startLat,
      startLng,
      dest.lat,
      dest.lng,
    );
    expect(actualDist, closeTo(targetMeters, 1.0));
  });

  test('GeoUtils.cardinalLabel maps bearings to French 8-wind cardinals', () {
    expect(GeoUtils.cardinalLabel(0), 'N');
    expect(GeoUtils.cardinalLabel(45), 'NE');
    expect(GeoUtils.cardinalLabel(90), 'E');
    expect(GeoUtils.cardinalLabel(180), 'S');
    expect(GeoUtils.cardinalLabel(270), 'O');
    expect(GeoUtils.cardinalLabel(359), 'N');
  });
}
