import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:cime/enums/snow_overlay_mode.dart';
import 'package:cime/enums/snow_quality.dart';
import 'package:cime/models/snow_lookup_table.dart';
import 'package:cime/models/snow_profile.dart';
import 'package:cime/utils/dem_terrain_utils.dart';
import 'package:cime/utils/terrarium_png_decoder.dart';

Uint8List _buildSyntheticBil(double Function(int px, int py) elevationAt) {
  final bytes = Uint8List(DemTerrainUtils.expectedBilBytes);
  final view = ByteData.sublistView(bytes);
  for (var py = 0; py < DemTerrainUtils.tileSize; py++) {
    for (var px = 0; px < DemTerrainUtils.tileSize; px++) {
      final idx = (py * DemTerrainUtils.tileSize + px) * 4;
      view.setFloat32(idx, elevationAt(px, py), Endian.little);
    }
  }
  return bytes;
}

void main() {
  group('DemTerrainUtils', () {
    test('calcule pente exacte et exposition Sud (180°) sur un plan incliné', () {
      const cellM = 10.0;
      final tan30 = math.tan(30.0 * math.pi / 180.0);
      // Altitude diminue quand py augmente (vers le Sud) => pente face Sud.
      final bil = _buildSyntheticBil((_, py) => 2500.0 - py * cellM * tan30);
      final grid = DemTerrainUtils.parseBilFloat32(bil);
      expect(grid, isNotNull);

      final sample = DemTerrainUtils.sampleTerrain(
        grid: grid!,
        px: 128,
        py: 128,
        cellSizeM: cellM,
      );
      expect(sample, isNotNull);
      expect(sample!.slopeDeg, closeTo(30.0, 0.2));
      expect(sample.aspectDeg, closeTo(180.0, 0.5));
    });

    test('calcule exposition Est (90°) et Nord (0°) correctement', () {
      const cellM = 10.0;
      final tan25 = math.tan(25.0 * math.pi / 180.0);

      // Altitude diminue quand px augmente (vers l'Est) => pente face Est.
      final eastGrid = DemTerrainUtils.parseBilFloat32(
        _buildSyntheticBil((px, _) => 2200.0 - px * cellM * tan25),
      )!;
      final east = DemTerrainUtils.sampleTerrain(
        grid: eastGrid,
        px: 100,
        py: 100,
        cellSizeM: cellM,
      )!;
      expect(east.slopeDeg, closeTo(25.0, 0.2));
      expect(east.aspectDeg, closeTo(90.0, 0.5));

      // Altitude augmente quand py augmente (vers le Sud) => pente face Nord.
      final northGrid = DemTerrainUtils.parseBilFloat32(
        _buildSyntheticBil((_, py) => 1500.0 + py * cellM * tan25),
      )!;
      final north = DemTerrainUtils.sampleTerrain(
        grid: northGrid,
        px: 100,
        py: 100,
        cellSizeM: cellM,
      )!;
      expect(north.slopeDeg, closeTo(25.0, 0.2));
      expect(north.aspectDeg, closeTo(0.0, 0.5));
    });

    test('renderSnowTileRgba colorie les zones enneigées en RGBA', () {
      final bil = _buildSyntheticBil((_, _) => 2400.0);
      final table = SnowLookupTable(
        sectorKey: '45.9_6.9',
        centerLat: 45.9,
        centerLng: 6.9,
        computedAtUtc: DateTime.utc(2026, 2, 1),
        seasonStartUtc: DateTime.utc(2025, 10, 1),
        weatherHoursCount: 100,
        profiles: List<SnowProfile>.filled(
          SnowLookupTable.totalProfiles,
          const SnowProfile(
            depthCm: 95.0,
            sweMm: 220.0,
            quality: SnowQuality.powder,
            surfaceTempC: -4.0,
            liquidWaterMm: 0.0,
            recentSnowCm: 25.0,
          ),
        ),
      );

      final rgba = DemTerrainUtils.renderSnowTileRgba(
        SnowTileRenderInput(
          bilBytes: bil,
          z: 13,
          y: 2890,
          table: table,
          mode: SnowOverlayMode.quality,
        ),
      );

      expect(rgba.length, DemTerrainUtils.expectedBilBytes);
      // Pixel central doit avoir la couleur Poudre (56, 189, 248, 185).
      const centerIdx = (128 * 256 + 128) * 4;
      expect(rgba[centerIdx], SnowQuality.powder.r);
      expect(rgba[centerIdx + 1], SnowQuality.powder.g);
      expect(rgba[centerIdx + 2], SnowQuality.powder.b);
      expect(rgba[centerIdx + 3], SnowQuality.powder.a);
    });

    test('parseTerrariumRgba décode exactement une altitude Terrarium', () {
      // 2500.5 m => 2500.5 + 32768 = 35268.5 => R=137, G=196, B=128
      final rgba = Uint8List(DemTerrainUtils.expectedBilBytes);
      for (var i = 0; i < DemTerrainUtils.tileSize * DemTerrainUtils.tileSize; i++) {
        rgba[i * 4] = 137;
        rgba[i * 4 + 1] = 196;
        rgba[i * 4 + 2] = 128;
        rgba[i * 4 + 3] = 255;
      }
      final grid = DemTerrainUtils.parseTerrariumRgba(rgba);
      expect(grid, isNotNull);
      expect(grid![0], closeTo(2500.5, 0.01));
    });

    test('TerrariumPngDecoder décode un PNG RGB compressé zlib sans GPU', () {
      // Construit un PNG 4x4 RGB8 (2500.5 m => R=137, G=196, B=128) avec filtre None.
      final rawScanlines = BytesBuilder();
      for (var y = 0; y < 4; y++) {
        rawScanlines.addByte(0); // filter None
        for (var x = 0; x < 4; x++) {
          rawScanlines.add(const <int>[137, 196, 128]);
        }
      }
      final compressed = zlib.encode(rawScanlines.takeBytes());

      Uint8List chunk(String type, List<int> data) {
        final out = BytesBuilder();
        final hdr = ByteData(8)..setUint32(0, data.length, Endian.big);
        for (var i = 0; i < 4; i++) {
          hdr.setUint8(4 + i, type.codeUnitAt(i));
        }
        out.add(hdr.buffer.asUint8List());
        out.add(data);
        out.add(const <int>[0, 0, 0, 0]); // CRC non vérifié par le décodeur
        return out.takeBytes();
      }

      final ihdr = ByteData(13)
        ..setUint32(0, 4, Endian.big)
        ..setUint32(4, 4, Endian.big)
        ..setUint8(8, 8) // bit depth
        ..setUint8(9, 2) // color type RGB
        ..setUint8(10, 0)
        ..setUint8(11, 0)
        ..setUint8(12, 0);

      final png = BytesBuilder()
        ..add(const <int>[137, 80, 78, 71, 13, 10, 26, 10])
        ..add(chunk('IHDR', ihdr.buffer.asUint8List()))
        ..add(chunk('IDAT', compressed))
        ..add(chunk('IEND', const <int>[]));

      final grid = TerrariumPngDecoder.decodeToElevationGrid(
        png.takeBytes(),
        targetSize: 4,
      );
      expect(grid, isNotNull);
      expect(grid!.length, 16);
      expect(grid[0], closeTo(2500.5, 0.01));
      expect(grid[15], closeTo(2500.5, 0.01));
    });
  });
}
