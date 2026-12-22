import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/core/provider/http_tile_client.dart';
import 'package:cime/enums/layer_type.dart';
import 'package:cime/exceptions/cime_exception.dart';
import 'package:cime/services/tile_cache_service.dart';

/// Suivi léger des tuiles réseau en cours de chargement par couche (pour les loaders UI).
final class LayerLoadingTracker extends ChangeNotifier {
  LayerLoadingTracker._();

  static final LayerLoadingTracker instance = LayerLoadingTracker._();

  final Map<LayerType, int> _inFlight = <LayerType, int>{};

  bool isLoading(LayerType layer) => (_inFlight[layer] ?? 0) > 0;

  void begin(LayerType layer) {
    final prev = _inFlight[layer] ?? 0;
    _inFlight[layer] = prev + 1;
    if (prev == 0) notifyListeners();
  }

  void end(LayerType layer) {
    final prev = _inFlight[layer] ?? 0;
    if (prev <= 1) {
      _inFlight.remove(layer);
      if (prev == 1) notifyListeners();
    } else {
      _inFlight[layer] = prev - 1;
    }
  }
}

/// TileProvider 100 % Offline-First haute performance avec annulation des tuiles hors écran.
/// Utilise systématiquement les tuiles téléchargées et en cache local en priorité.
final class CachedIgnTileProvider extends TileProvider {
  CachedIgnTileProvider({
    required this.layer,
    required this.cacheService,
    required this.httpClient,
    this.strictDownloadedOnly,
  });

  final LayerType layer;
  final TileCacheService cacheService;
  final HttpTileClient httpClient;

  /// Quand `true`, ignore totalement la RAM, le cache temporaire et le réseau :
  /// n'affiche strictement que les tuiles téléchargées (`is_downloaded = 1`).
  final bool Function()? strictDownloadedOnly;

  @override
  bool get supportsCancelLoading => true;

  @override
  ImageProvider<Object> getImageWithCancelLoadingSupport(
    TileCoordinates coordinates,
    TileLayer options,
    Future<void> cancelLoading,
  ) {
    return _CachedTileImageProvider(
      layer: layer,
      z: coordinates.z,
      x: coordinates.x,
      y: coordinates.y,
      cacheService: cacheService,
      httpClient: httpClient,
      cancelLoading: cancelLoading,
      strictDownloadedOnly: strictDownloadedOnly?.call() ?? false,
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
    required this.cancelLoading,
    required this.strictDownloadedOnly,
  });

  final LayerType layer;
  final int z;
  final int x;
  final int y;
  final TileCacheService cacheService;
  final HttpTileClient httpClient;
  final Future<void> cancelLoading;
  final bool strictDownloadedOnly;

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
      codec: _loadAsync(key, decode),
      scale: 1.0,
    );
  }

  Future<ui.Codec> _loadAsync(
    _CachedTileImageProvider key,
    ImageDecoderCallback decode,
  ) async {
    // Mode hors-ligne strict : n'affiche QUE les tuiles explicitement téléchargées
    // (`is_downloaded = 1`), ignore RAM, cache temporaire et réseau.
    if (strictDownloadedOnly) {
      final downloaded =
          await cacheService.getDownloadedTile(layer.id, z, x, y);
      return _decodeBytes(decode, downloaded ?? _transparentPng);
    }

    // 1. L1 RAM synchrone
    Uint8List? bytes = cacheService.getMemoryTile(layer.id, z, x, y);
    var isCancelled = false;
    cancelLoading.then((_) => isCancelled = true);

    // 2. L2 SQLite WAL (file LIFO annulable : les tuiles hors écran sont ignorées)
    if (bytes == null) {
      bytes = await cacheService.getTile(
        layer.id,
        z,
        x,
        y,
        cancelLoading: cancelLoading,
      );
      if (isCancelled) {
        PaintingBinding.instance.imageCache.evict(key);
        return _decodeBytes(decode, _transparentPng);
      }
    }

    // 3. Réseau HTTP/2 LIFO annulable uniquement si absente localement.
    if (bytes == null) {
      LayerLoadingTracker.instance.begin(layer);
      try {
        final url = layer == LayerType.skiResorts
            ? IgnConfig.buildOpenSnowMapUrl(z: z, x: x, y: y)
            : IgnConfig.buildWmtsUrl(
                layer: layer.id,
                format: layer.format,
                z: z,
                x: x,
                y: y,
              );
        bytes = await httpClient.fetchTileBytes(
          url,
          cancelLoading: cancelLoading,
        );
        cacheService.queueTileSave(layer.id, z, x, y, bytes);
      } on TileCancelledException {
        PaintingBinding.instance.imageCache.evict(key);
        return _decodeBytes(decode, _transparentPng);
      } on TileDownloadException catch (e) {
        if (e.statusCode == 400 || e.statusCode == 404) {
          return _decodeBytes(decode, _transparentPng);
        }
        PaintingBinding.instance.imageCache.evict(key);
        return _decodeBytes(decode, _transparentPng);
      } catch (_) {
        PaintingBinding.instance.imageCache.evict(key);
        return _decodeBytes(decode, _transparentPng);
      } finally {
        LayerLoadingTracker.instance.end(layer);
      }
    }

    return _decodeBytes(decode, bytes);
  }

  Future<ui.Codec> _decodeBytes(
    ImageDecoderCallback decode,
    Uint8List bytes,
  ) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    return decode(buffer);
  }

  @override
  bool operator ==(Object other) {
    return other is _CachedTileImageProvider &&
        other.layer == layer &&
        other.z == z &&
        other.x == x &&
        other.y == y &&
        other.strictDownloadedOnly == strictDownloadedOnly;
  }

  @override
  int get hashCode => Object.hash(layer, z, x, y, strictDownloadedOnly);
}
