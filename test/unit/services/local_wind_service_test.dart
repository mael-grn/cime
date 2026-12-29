// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:cime/core/config/open_meteo_config.dart';
import 'package:cime/services/local_wind_service.dart';

void main() {
  group('OpenMeteoConfig.localWindCellFor', () {
    test('separates Alpe d Huez village and Pic Blanc into distinct 2km cells', () {
      final village = OpenMeteoConfig.localWindCellFor(45.0924, 6.0699);
      final summit = OpenMeteoConfig.localWindCellFor(45.1280, 6.1270);
      expect(village.key, isNot(summit.key));
      expect((village.lat - 45.0924).abs(), lessThanOrEqualTo(0.01));
      expect((summit.lat - 45.1280).abs(), lessThanOrEqualTo(0.01));
    });
  });

  group('LocalWindService.parseLocalWindBatchJson', () {
    test('parses single-point Open-Meteo JSON', () {
      final body = jsonEncode(<String, Object?>{
        'hourly': <String, Object?>{
          'time': <String>['2027-01-02T11:00', '2027-01-02T12:00'],
          'wind_speed_10m': <double>[6.8, 13.4],
          'wind_gusts_10m': <double>[13.0, 50.8],
        },
      });
      final parsed = LocalWindService.parseLocalWindBatchJson(body);
      expect(parsed, hasLength(1));
      final t11 = DateTime.utc(2027, 1, 2, 11).millisecondsSinceEpoch ~/ 1000;
      final t12 = DateTime.utc(2027, 1, 2, 12).millisecondsSinceEpoch ~/ 1000;
      expect(parsed.first[t11]?.windKmh, 6.8);
      expect(parsed.first[t11]?.gustsKmh, 13.0);
      expect(parsed.first[t12]?.windKmh, 13.4);
      expect(parsed.first[t12]?.gustsKmh, 50.8);
    });

    test('parses multi-point batch Open-Meteo JSON', () {
      final body = jsonEncode(<Object?>[
        <String, Object?>{
          'hourly': <String, Object?>{
            'time': <String>['2027-01-02T12:00'],
            'wind_speed_10m': <double>[5.0],
            'wind_gusts_10m': <double>[14.0],
          },
        },
        <String, Object?>{
          'hourly': <String, Object?>{
            'time': <String>['2027-01-02T12:00'],
            'wind_speed_10m': <double>[18.0],
            'wind_gusts_10m': <double>[52.0],
          },
        },
      ]);
      final parsed = LocalWindService.parseLocalWindBatchJson(body);
      expect(parsed, hasLength(2));
      final t12 = DateTime.utc(2027, 1, 2, 12).millisecondsSinceEpoch ~/ 1000;
      expect(parsed[0][t12]?.gustsKmh, 14.0);
      expect(parsed[1][t12]?.gustsKmh, 52.0);
    });
  });
}
