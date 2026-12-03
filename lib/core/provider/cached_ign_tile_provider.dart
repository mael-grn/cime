import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/core/provider/http_tile_client.dart';
import 'package:cime/enums/layer_type.dart';
import 'package:cime/services/tile_cache_service.dart';

/// TileProvider 100 % Offline-First haute performance :
/// 1. Lecture synchrone L1 RAM (< 0.1 ms).
/// 2. Lecture L2 SQLite WAL.
/// 3. Fetch HTTP/2 multiplexé -> affichage immédiat + écriture SQLite batchée non-bloquante.
final class CachedIgnTileProvider extends TileProvider {
  CachedIgnTileProvider({
    required this.layer,
    required this.cacheService,
    required this.httpClient,
    this.offlineOnly = false,
  });

  final LayerType layer;
  final TileCacheService cacheService;
  final HttpTileClient httpClient;
  final bool offlineOnly;

  @override
  ImageProvider<Object> getImage(
    TileCoordinates coordinates,
    TileLayer options,
  ) {
    return _CachedTileImageProvider(
      layer: layer,
      z: coordinates.z,
      x: coordinates.x,
      y: coordinates.y,
      cacheService: cacheService,
      httpClient: httpClient,
      offlineOnly: offlineOnly,
    );
  }
}

final class _CachedTileImageProvider
    extends ImageProvider<_CachedTileImageProvider> {
  const _CachedTileImageProvider({
    required this.layer,
    required this.z,
    required this.x,
    required this.y,
    required this.cacheService,
    required this.httpClient,
    required this.offlineOnly,
  });

  final LayerType layer;
  final int z;
  final int x;
  final int y;
  final TileCacheService cacheService;
  final HttpTileClient httpClient;
  final bool offlineOnly;

  static final Uint8List _transparentPng = Uint8List.fromList(const <int>[
    0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
    0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
    0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
    0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
    0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
    0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
  ]);

  @override
  Future<_CachedTileImageProvider> obtainKey(ImageConfiguration configuration) {
    return SynchronousFuture<_CachedTileImageProvider>(this);
  }

  @override
  ImageStreamCompleter loadImage(
    _CachedTileImageProvider key,
    ImageDecoderCallback decode,
  ) {
    return MultiFrameImageStreamCompleter(
      codec: _loadAsync(decode),
      scale: 1.0,
    );
  }

  Future<ui.Codec> _loadAsync(ImageDecoderCallback decode) async {
    // 1. L1 RAM synchrone
    Uint8List? bytes = cacheService.getMemoryTile(layer.id, z, x, y);

    // 2. L2 SQLite WAL
    bytes ??= await cacheService.getTile(layer.id, z, x, y);

    // 3. Réseau HTTP/2 + mise en file SQLite non-bloquante
    if (bytes == null && !offlineOnly) {
      try {
        final url = IgnConfig.buildWmtsUrl(
          layer: layer.id,
          format: layer.format,
          z: z,
          x: x,
          y: y,
        );
        bytes = await httpClient.fetchTileBytes(url);
        cacheService.queueTileSave(layer.id, z, x, y, bytes);
      } catch (_) {
        bytes = _transparentPng;
      }
    }

    final buffer = await ui.ImmutableBuffer.fromUint8List(
      bytes ?? _transparentPng,
    );
    return decode(buffer);
  }

  @override
  bool operator ==(Object other) {
    return other is _CachedTileImageProvider &&
        other.layer == layer &&
        other.z == z &&
        other.x == x &&
        other.y == y &&
        other.offlineOnly == offlineOnly;
  }

  @override
  int get hashCode => Object.hash(layer, z, x, y, offlineOnly);
}
