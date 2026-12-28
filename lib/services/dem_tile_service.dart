// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:collection';
import 'package:flutter/foundation.dart';
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/core/provider/http_tile_client.dart';
import 'package:cime/services/tile_cache_service.dart';
import 'package:cime/utils/dem_horizon_utils.dart';
import 'package:cime/utils/dem_terrain_utils.dart';
import 'package:cime/utils/terrarium_png_decoder.dart';

Float32List? _decodeTerrariumGridIsolate(
  ({Uint8List bytes, int targetSize}) input,
) {
  return TerrariumPngDecoder.decodeToElevationGrid(
    input.bytes,
    targetSize: input.targetSize,
  );
}

/// Service de récupération et cache persistant des tuiles MNT Web Mercator (AWS Terrarium PNG).
/// 100 % pur CPU (aucun readback GPU Vulkan/Impeller).
final class DemTileService {
  const DemTileService({
    required TileCacheService cacheService,
    required HttpTileClient httpClient,
  })  : _cacheService = cacheService,
        _httpClient = httpClient;

  static const int maxDemZoom = 13;
  static const int minDemZoom = 6;
  static const int _maxDecodedGrids = 16;

  /// Cache mémoire LRU des grilles d'altitude déjà décodées (évite de redécoder
  /// le même PNG 256×256 sur le thread UI lors d'échantillonnages rapprochés).
  static final LinkedHashMap<String, Float32List> _decodedGridCache =
      LinkedHashMap<String, Float32List>();

  final TileCacheService _cacheService;
  final HttpTileClient _httpClient;

  /// Charge les octets PNG d'une tuile Terrarium (L1 RAM -> L2 SQLite -> HTTPS).
  Future<Uint8List?> fetchDemPngTile({
    required int z,
    required int x,
    required int y,
    bool offlineOnly = false,
    Future<void>? cancelLoading,
  }) async {
    final mem =
        _cacheService.getMemoryTile(IgnConfig.terrariumDemLayer, z, x, y);
    if (mem != null) return mem;

    final cached = await _cacheService.getTile(
      IgnConfig.terrariumDemLayer,
      z,
      x,
      y,
      cancelLoading: cancelLoading,
    );
    if (cached != null) return cached;

    if (offlineOnly) return null;

    final url = IgnConfig.buildTerrariumUrl(z: z, x: x, y: y);
    final bytes = await _httpClient.fetchTileBytes(
      url,
      cancelLoading: cancelLoading,
    );
    _cacheService.queueTileSave(IgnConfig.terrariumDemLayer, z, x, y, bytes);
    return bytes;
  }

  /// Échantillonne altitude, pente et exposition en un point géographique précis
  /// à pleine résolution (256×256, ~13,5 m/px à z=13, pur CPU).
  Future<({double elevationM, double slopeDeg, double aspectDeg})?> samplePoint({
    required double lat,
    required double lng,
    int zoom = 13,
    bool offlineOnly = false,
  }) async {
    final clampedZ = zoom.clamp(minDemZoom, maxDemZoom);
    const sampleGrid = DemTerrainUtils.tileSize;
    final loc = DemTerrainUtils.latLngToTilePixel(
      lat: lat,
      lng: lng,
      zoom: clampedZ,
      gridSize: sampleGrid,
    );
    final gridKey = '$clampedZ/${loc.x}/${loc.y}/$sampleGrid';
    var grid = _decodedGridCache.remove(gridKey);
    if (grid != null) {
      _decodedGridCache[gridKey] = grid;
    } else {
      final pngBytes = await fetchDemPngTile(
        z: clampedZ,
        x: loc.x,
        y: loc.y,
        offlineOnly: offlineOnly,
      );
      if (pngBytes == null) return null;

      grid = await compute(
        _decodeTerrariumGridIsolate,
        (bytes: pngBytes, targetSize: sampleGrid),
      );
      if (grid == null) return null;
      _decodedGridCache[gridKey] = grid;
      while (_decodedGridCache.length > _maxDecodedGrids) {
        _decodedGridCache.remove(_decodedGridCache.keys.first);
      }
    }

    final cellSizeM = DemTerrainUtils.metersPerPixelAtTile(
      clampedZ,
      loc.y,
      gridSize: sampleGrid,
    );
    return DemTerrainUtils.sampleTerrain(
      grid: grid,
      px: loc.px,
      py: loc.py,
      cellSizeM: cellSizeM,
      gridSize: sampleGrid,
    );
  }

  /// Échantillonne plusieurs points géographiques en mutualisant le chargement
  /// et le décodage de chaque tuile MNT (1 seul décodage PNG par tuile).
  Future<List<({double elevationM, double slopeDeg, double aspectDeg})?>>
      samplePoints({
    required List<({double lat, double lng})> points,
    int zoom = 13,
    bool offlineOnly = false,
  }) async {
    if (points.isEmpty) {
      return const <({double elevationM, double slopeDeg, double aspectDeg})?>[];
    }

    final clampedZ = zoom.clamp(minDemZoom, maxDemZoom);
    const sampleGrid = DemTerrainUtils.tileSize;
    final tileGroups = <String, List<({int index, int x, int y, int px, int py})>>{};

    for (var i = 0; i < points.length; i++) {
      final loc = DemTerrainUtils.latLngToTilePixel(
        lat: points[i].lat,
        lng: points[i].lng,
        zoom: clampedZ,
        gridSize: sampleGrid,
      );
      final key = '${loc.x}_${loc.y}';
      tileGroups.putIfAbsent(
        key,
        () => <({int index, int x, int y, int px, int py})>[],
      ).add((index: i, x: loc.x, y: loc.y, px: loc.px, py: loc.py));
    }

    final results = List<({double elevationM, double slopeDeg, double aspectDeg})?>.filled(
      points.length,
      null,
    );

    await Future.wait<void>(
      tileGroups.values.map((group) async {
        final first = group.first;
        final pngBytes = await fetchDemPngTile(
          z: clampedZ,
          x: first.x,
          y: first.y,
          offlineOnly: offlineOnly,
        ).catchError((Object _) => null);
        if (pngBytes == null) return;

        final grid = TerrariumPngDecoder.decodeToElevationGrid(
          pngBytes,
          targetSize: sampleGrid,
        );
        if (grid == null) return;

        final cellSizeM = DemTerrainUtils.metersPerPixelAtTile(
          clampedZ,
          first.y,
          gridSize: sampleGrid,
        );
        for (final item in group) {
          results[item.index] = DemTerrainUtils.sampleTerrain(
            grid: grid,
            px: item.px,
            py: item.py,
            cellSizeM: cellSizeM,
            gridSize: sampleGrid,
          );
        }
      }),
    );

    return results;
  }

  /// Calcule le profil d'horizon topographique 360° (ombres portées + SVF réel)
  /// autour d'un point à z=12 (~27 m/px) sur une mosaïque 3×3 tuiles (768×768, rayon ~5 km,
  /// sans effet de bord). Les tuiles voisines absentes hors-ligne sont ignorées proprement.
  Future<HorizonProfile> sampleHorizonProfile({
    required double lat,
    required double lng,
    bool offlineOnly = false,
  }) async {
    const horizonZoom = 12;
    const tileSz = DemTerrainUtils.tileSize;
    const mosaicSz = tileSz * 3;
    const maxTile = (1 << horizonZoom) - 1;
    final loc = DemTerrainUtils.latLngToTilePixel(
      lat: lat,
      lng: lng,
      zoom: horizonZoom,
      gridSize: tileSz,
    );

    final futures = <Future<Uint8List?>>[];
    for (var dy = -1; dy <= 1; dy++) {
      for (var dx = -1; dx <= 1; dx++) {
        final tx = loc.x + dx;
        final ty = loc.y + dy;
        if (tx < 0 || tx > maxTile || ty < 0 || ty > maxTile) {
          futures.add(Future<Uint8List?>.value(null));
        } else {
          futures.add(
            fetchDemPngTile(
              z: horizonZoom,
              x: tx,
              y: ty,
              offlineOnly: offlineOnly,
            ).catchError((Object _) => null),
          );
        }
      }
    }

    final tilesBytes = await Future.wait<Uint8List?>(futures);
    if (tilesBytes[4] == null) return HorizonProfile.flat;

    final mosaic = Float32List(mosaicSz * mosaicSz)
      ..fillRange(0, mosaicSz * mosaicSz, double.nan);
    for (var dy = 0; dy < 3; dy++) {
      for (var dx = 0; dx < 3; dx++) {
        final bytes = tilesBytes[dy * 3 + dx];
        if (bytes == null) continue;
        final tileGrid = TerrariumPngDecoder.decodeToElevationGrid(
          bytes,
          targetSize: tileSz,
        );
        if (tileGrid == null) continue;
        final baseX = dx * tileSz;
        final baseY = dy * tileSz;
        for (var y = 0; y < tileSz; y++) {
          final dstRow = (baseY + y) * mosaicSz + baseX;
          final srcRow = y * tileSz;
          mosaic.setRange(dstRow, dstRow + tileSz, tileGrid, srcRow);
        }
      }
    }

    final cellSizeM = DemTerrainUtils.metersPerPixelAtTile(
      horizonZoom,
      loc.y,
      gridSize: tileSz,
    );
    return DemHorizonUtils.computeFromGrid(
      grid: mosaic,
      gridSize: mosaicSz,
      originPx: tileSz + loc.px,
      originPy: tileSz + loc.py,
      cellSizeM: cellSizeM,
      maxSteps: 180,
    );
  }
}
