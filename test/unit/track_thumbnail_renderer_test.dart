// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:cime/core/provider/cache_database.dart';
import 'package:cime/core/provider/http_tile_client.dart';
import 'package:cime/core/provider/tile_memory_cache.dart';
import 'package:cime/enums/layer_type.dart';
import 'package:cime/models/elevation_point.dart';
import 'package:cime/models/track.dart';
import 'package:cime/services/tile_cache_service.dart';
import 'package:cime/services/track_thumbnail_renderer.dart';

Future<Uint8List> _buildSolidTilePng(ui.Color color) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder, const ui.Rect.fromLTWH(0, 0, 256, 256));
  canvas.drawRect(
    const ui.Rect.fromLTWH(0, 0, 256, 256),
    ui.Paint()..color = color,
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(256, 256);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  if (data == null) {
    throw StateError('Impossible de générer la tuile PNG de test');
  }
  return data.buffer.asUint8List();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TrackThumbnailRenderer', () {
    test('génère un PNG 256x256 complet avec les tuiles en mémoire', () async {
      final tilePng = await _buildSolidTilePng(const ui.Color(0xFF33AA55));
      const lat = 45.9237;
      const lng = 6.8694;
      const zoom = 14;
      final center = TrackThumbnailRenderer.latLngToWorldTile(lat, lng, zoom);
      final minX = (center.$1 - 0.5).floor();
      final maxX = (center.$1 + 0.5).floor();
      final minY = (center.$2 - 0.5).floor();
      final maxY = (center.$2 + 0.5).floor();

      final memCache = TileMemoryCache(maxEntries: 16);
      for (var ty = minY; ty <= maxY; ty++) {
        for (var tx = minX; tx <= maxX; tx++) {
          memCache.put(
            TileMemoryCache.keyOf(LayerType.planIgn.id, zoom, tx, ty),
            tilePng,
          );
        }
      }

      final httpClient = HttpTileClient(
        client: MockClient((_) async => http.Response('', 500)),
      );
      final cacheService = TileCacheService(
        database: CacheDatabase.instance,
        httpClient: httpClient,
        memoryCache: memCache,
      );

      final track = Track(
        id: 'pt_chamonix',
        name: 'Chamonix',
        points: const <ElevationPoint>[
          ElevationPoint(lat: lat, lng: lng, elevationM: 1035),
        ],
        createdAt: DateTime(2026, 1, 1),
        isPoint: true,
      );

      final result = await TrackThumbnailRenderer.render(
        track: track,
        cacheService: cacheService,
        httpClient: httpClient,
      );

      expect(result, isNotNull);
      if (result == null) return;
      expect(result.isComplete, isTrue);
      // Signature PNG valide
      expect(
        result.bytes.sublist(0, 8),
        equals(<int>[137, 80, 78, 71, 13, 10, 26, 10]),
      );

      final codec = await ui.instantiateImageCodec(result.bytes);
      final frame = await codec.getNextFrame();
      expect(frame.image.width, 256);
      expect(frame.image.height, 256);
      frame.image.dispose();
      codec.dispose();
      httpClient.dispose();
    });

    test('retourne null si la trace ne contient aucun point', () async {
      final httpClient = HttpTileClient(
        client: MockClient((_) async => http.Response('', 500)),
      );
      final cacheService = TileCacheService(
        database: CacheDatabase.instance,
        httpClient: httpClient,
      );
      final emptyTrack = Track(
        id: 'empty',
        name: 'Vide',
        points: const <ElevationPoint>[],
        createdAt: DateTime(2026, 1, 1),
      );

      final result = await TrackThumbnailRenderer.render(
        track: emptyTrack,
        cacheService: cacheService,
        httpClient: httpClient,
      );

      expect(result, isNull);
      httpClient.dispose();
    });
  });
}
