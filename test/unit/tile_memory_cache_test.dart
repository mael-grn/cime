// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:cime/core/provider/tile_memory_cache.dart';

void main() {
  group('TileMemoryCache', () {
    test('évince l’entrée la moins récemment utilisée au-delà de maxEntries', () {
      final cache = TileMemoryCache(maxEntries: 2);
      final a = Uint8List.fromList(<int>[1]);
      final b = Uint8List.fromList(<int>[2]);
      final c = Uint8List.fromList(<int>[3]);

      cache.put('k1', a);
      cache.put('k2', b);
      // Accès à k1 => k2 devient le moins récent
      expect(cache.get('k1'), a);

      cache.put('k3', c);
      expect(cache.length, 2);
      expect(cache.get('k2'), isNull);
      expect(cache.get('k1'), a);
      expect(cache.get('k3'), c);
    });
  });
}
