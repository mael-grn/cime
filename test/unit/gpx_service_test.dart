// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter_test/flutter_test.dart';
import 'package:cime/exceptions/cime_exception.dart';
import 'package:cime/services/gpx_service.dart';

void main() {
  const gpxService = GpxService();

  const sampleGpx = '''
<?xml version="1.0" encoding="UTF-8"?>
<gpx version="1.1" creator="CIME">
  <wpt lat="45.9688" lon="6.8902">
    <name>Col des Crochues</name>
    <ele>2704</ele>
  </wpt>
  <trk>
    <name>Sortie Crochues</name>
    <trkseg>
      <trkpt lat="45.9510" lon="6.8790"><ele>1900</ele></trkpt>
      <trkpt lat="45.9688" lon="6.8902"><ele>2700</ele></trkpt>
    </trkseg>
  </trk>
</gpx>
''';

  group('GpxService', () {
    test('parse puis ré-exporte un GPX valide', () async {
      final track = await gpxService.parseGpx(sampleGpx, id: 'test_1');
      expect(track.name, 'Sortie Crochues');
      expect(track.points.length, 2);
      expect(track.waypoints.length, 1);
      expect(track.elevationGainMeters, 800);

      final exported = gpxService.exportGpx(track);
      expect(exported, contains('Sortie Crochues'));
      expect(exported, contains('Col des Crochues'));
    });

    test('lève GpxParseException sur un XML corrompu', () async {
      await expectLater(
        () => gpxService.parseGpx('<gpx><broken', id: 'bad'),
        throwsA(isA<GpxParseException>()),
      );
    });
  });
}
