import 'dart:typed_data';
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/core/provider/http_tile_client.dart';
import 'package:cime/services/tile_cache_service.dart';
import 'package:cime/utils/dem_terrain_utils.dart';
import 'package:cime/utils/terrarium_png_decoder.dart';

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

    final cached =
        await _cacheService.getTile(IgnConfig.terrariumDemLayer, z, x, y);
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

  /// Échantillonne altitude, pente et exposition en un point géographique précis (pur CPU).
  Future<({double elevationM, double slopeDeg, double aspectDeg})?> samplePoint({
    required double lat,
    required double lng,
    int zoom = 13,
    bool offlineOnly = false,
  }) async {
    final clampedZ = zoom.clamp(minDemZoom, maxDemZoom);
    final loc = DemTerrainUtils.latLngToTilePixel(
      lat: lat,
      lng: lng,
      zoom: clampedZ,
      gridSize: DemTerrainUtils.fastRenderSize,
    );
    final pngBytes = await fetchDemPngTile(
      z: clampedZ,
      x: loc.x,
      y: loc.y,
      offlineOnly: offlineOnly,
    );
    if (pngBytes == null) return null;

    final grid = TerrariumPngDecoder.decodeToElevationGrid(
      pngBytes,
      targetSize: DemTerrainUtils.fastRenderSize,
    );
    if (grid == null) return null;

    final cellSizeM = DemTerrainUtils.metersPerPixelAtTile(
      clampedZ,
      loc.y,
      gridSize: DemTerrainUtils.fastRenderSize,
    );
    return DemTerrainUtils.sampleTerrain(
      grid: grid,
      px: loc.px,
      py: loc.py,
      cellSizeM: cellSizeM,
      gridSize: DemTerrainUtils.fastRenderSize,
    );
  }
}
