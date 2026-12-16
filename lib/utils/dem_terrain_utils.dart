import 'dart:math' as math;
import 'dart:typed_data';
import 'package:cime/enums/snow_overlay_mode.dart';
import 'package:cime/models/snow_lookup_table.dart';
import 'package:cime/utils/terrarium_png_decoder.dart';

/// Paramètres sérialisables pour le rendu d'une tuile neige dans l'Isolate persistant.
final class SnowTileRenderInput {
  const SnowTileRenderInput({
    required this.bilBytes,
    required this.z,
    required this.y,
    required this.table,
    required this.mode,
    this.gridSize = DemTerrainUtils.tileSize,
  });

  final Uint8List bilBytes;
  final int z;
  final int y;
  final SnowLookupTable table;
  final SnowOverlayMode mode;
  final int gridSize;
}

/// Utilitaires purs de décodage MNT (BIL 32-bit / Terrarium RGBA) et dérivation pente/exposition.
abstract final class DemTerrainUtils {
  static const int tileSize = 256;
  static const int fastRenderSize = 64;
  static const int expectedBilBytes = tileSize * tileSize * 4;
  static const double _radToDeg = 180.0 / math.pi;

  /// Décode un buffer BIL 32-bit IEEE 754 little-endian en grille d'altitudes.
  static Float32List? parseBilFloat32(
    Uint8List bytes, {
    int gridSize = tileSize,
  }) {
    final expected = gridSize * gridSize * 4;
    if (bytes.length < expected) return null;
    final view = ByteData.sublistView(bytes, 0, expected);
    final grid = Float32List(gridSize * gridSize);
    for (var i = 0; i < grid.length; i++) {
      grid[i] = view.getFloat32(i * 4, Endian.little);
    }
    return grid;
  }

  /// Décode des pixels RGBA8888 d'une tuile AWS Terrarium en grille d'altitudes (m).
  /// Formule Terrarium : `elevation = (R * 256 + G + B / 256) - 32768`.
  static Float32List? parseTerrariumRgba(
    Uint8List rgbaBytes, {
    int gridSize = tileSize,
  }) {
    final expected = gridSize * gridSize * 4;
    if (rgbaBytes.length < expected) return null;
    final grid = Float32List(gridSize * gridSize);
    for (var i = 0; i < grid.length; i++) {
      final o = i * 4;
      grid[i] =
          (rgbaBytes[o] * 256.0 + rgbaBytes[o + 1] + rgbaBytes[o + 2] / 256.0) -
              32768.0;
    }
    return grid;
  }

  /// Résolution sol (mètres par pixel) au centre d'une tuile Web Mercator (base 256 px).
  static double metersPerPixelAtTile(
    int z,
    int y, {
    int gridSize = tileSize,
  }) {
    final n = math.pow(2.0, z).toDouble();
    final mercN = math.pi * (1.0 - 2.0 * (y + 0.5) / n);
    final latRad = math.atan(_sinh(mercN));
    final base256 = (156543.03392 * math.cos(latRad) / n).clamp(0.5, 50000.0);
    return base256 * (tileSize / gridSize);
  }

  /// Extrait altitude, pente (°) et exposition (° depuis le Nord) à un pixel (Horn 3×3).
  static ({double elevationM, double slopeDeg, double aspectDeg})? sampleTerrain({
    required Float32List grid,
    required int px,
    required int py,
    required double cellSizeM,
    int gridSize = tileSize,
  }) {
    final center = grid[py * gridSize + px];
    if (!_isValidElevation(center)) return null;

    final maxIdx = gridSize - 1;
    double at(int x, int y) {
      final cx = x < 0 ? 0 : (x > maxIdx ? maxIdx : x);
      final cy = y < 0 ? 0 : (y > maxIdx ? maxIdx : y);
      final v = grid[cy * gridSize + cx];
      return _isValidElevation(v) ? v : center;
    }

    final a = at(px - 1, py - 1);
    final b = at(px, py - 1);
    final c = at(px + 1, py - 1);
    final d = at(px - 1, py);
    final f = at(px + 1, py);
    final g = at(px - 1, py + 1);
    final h = at(px, py + 1);
    final i = at(px + 1, py + 1);

    // Différence finie unilatérale sur les bords de tuile (évite de diviser la pente par 2).
    final invDx = (px == 0 || px == maxIdx)
        ? 1.0 / (4.0 * cellSizeM)
        : 1.0 / (8.0 * cellSizeM);
    final invDy = (py == 0 || py == maxIdx)
        ? 1.0 / (4.0 * cellSizeM)
        : 1.0 / (8.0 * cellSizeM);
    final dzdx = ((c + 2.0 * f + i) - (a + 2.0 * d + g)) * invDx;
    final dzdy = ((g + 2.0 * h + i) - (a + 2.0 * b + c)) * invDy;

    final slopeDeg = math.atan(math.sqrt(dzdx * dzdx + dzdy * dzdy)) * _radToDeg;
    final aspectDeg = (math.atan2(-dzdx, dzdy) * _radToDeg + 360.0) % 360.0;

    return (elevationM: center, slopeDeg: slopeDeg, aspectDeg: aspectDeg);
  }

  /// Génère une tuile RGBA à partir d'une tuile BIL 32-bit.
  static Uint8List renderSnowTileRgba(SnowTileRenderInput input) {
    final grid = parseBilFloat32(input.bilBytes, gridSize: input.gridSize);
    if (grid == null) return Uint8List(input.gridSize * input.gridSize * 4);
    return _renderGridToRgba(grid, input);
  }

  /// Génère une tuile RGBA à partir des pixels RGBA Terrarium.
  static Uint8List renderSnowTileFromTerrariumRgba(SnowTileRenderInput input) {
    final grid = parseTerrariumRgba(input.bilBytes, gridSize: input.gridSize);
    if (grid == null) return Uint8List(input.gridSize * input.gridSize * 4);
    return _renderGridToRgba(grid, input);
  }

  /// Génère une tuile RGBA directement depuis les octets PNG Terrarium (100 % CPU, zéro GPU).
  static Uint8List renderSnowTileFromTerrariumPng(SnowTileRenderInput input) {
    final grid = TerrariumPngDecoder.decodeToElevationGrid(
      input.bilBytes,
      targetSize: input.gridSize,
    );
    if (grid == null) return Uint8List(input.gridSize * input.gridSize * 4);
    return _renderGridToRgba(grid, input);
  }

  static Uint8List _renderGridToRgba(
    Float32List grid,
    SnowTileRenderInput input,
  ) {
    final size = input.gridSize;
    final rgba = Uint8List(size * size * 4);
    final cellSizeM = metersPerPixelAtTile(input.z, input.y, gridSize: size);
    final table = input.table;
    final isDepth = input.mode == SnowOverlayMode.depth;

    for (var py = 0; py < size; py++) {
      for (var px = 0; px < size; px++) {
        final terrain = sampleTerrain(
          grid: grid,
          px: px,
          py: py,
          cellSizeM: cellSizeM,
          gridSize: size,
        );
        if (terrain == null) continue;

        final profile = table.lookup(
          elevationM: terrain.elevationM,
          slopeDeg: terrain.slopeDeg,
          aspectDeg: terrain.aspectDeg,
        );

        final int r;
        final int g;
        final int b;
        final int a;
        if (isDepth) {
          final c = SnowLookupTable.depthToRgba(
            profile.depthCm,
            minDepthCm: table.bareSnowThresholdCm,
          );
          r = c.$1;
          g = c.$2;
          b = c.$3;
          a = c.$4;
        } else {
          final q = profile.quality;
          r = q.r;
          g = q.g;
          b = q.b;
          a = q.a;
        }

        if (a == 0) continue;
        final outIdx = (py * size + px) * 4;
        rgba[outIdx] = r;
        rgba[outIdx + 1] = g;
        rgba[outIdx + 2] = b;
        rgba[outIdx + 3] = a;
      }
    }

    return rgba;
  }

  /// Convertit une coordonnée géographique en tuile + pixel local.
  static ({int x, int y, int px, int py}) latLngToTilePixel({
    required double lat,
    required double lng,
    required int zoom,
    int gridSize = tileSize,
  }) {
    final n = math.pow(2.0, zoom).toDouble();
    final xFloat = (lng + 180.0) / 360.0 * n;
    final latRad = lat * math.pi / 180.0;
    final yFloat =
        (1.0 - math.log(math.tan(latRad) + 1.0 / math.cos(latRad)) / math.pi) /
            2.0 *
            n;

    final x = xFloat.floor();
    final y = yFloat.floor();
    final px = ((xFloat - x) * gridSize).floor().clamp(0, gridSize - 1);
    final py = ((yFloat - y) * gridSize).floor().clamp(0, gridSize - 1);
    return (x: x, y: y, px: px, py: py);
  }

  static bool _isValidElevation(double v) =>
      v.isFinite && v > -500.0 && v < 9000.0;

  static double _sinh(double x) => (math.exp(x) - math.exp(-x)) / 2.0;
}
