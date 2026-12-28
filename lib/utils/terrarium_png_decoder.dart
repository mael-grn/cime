// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:io';
import 'dart:typed_data';

/// Décodeur PNG pur CPU (via `dart:io` zlib) dédié aux tuiles MNT AWS Terrarium.
/// Élimine totalement les appels `ui.Image.toByteData()` (readback GPU Vulkan/Mali).
abstract final class TerrariumPngDecoder {
  static const List<int> _pngSig = <int>[137, 80, 78, 71, 13, 10, 26, 10];

  /// Décode une tuile PNG Terrarium (RGB/RGBA 8-bit non entrelacée) en grille d'altitudes (m).
  /// Si [targetSize] < width (ex. 128 pour une tuile 256), sous-échantillonne à la volée.
  static Float32List? decodeToElevationGrid(
    Uint8List pngBytes, {
    int targetSize = 128,
  }) {
    if (pngBytes.length < 33) return null;
    for (var i = 0; i < 8; i++) {
      if (pngBytes[i] != _pngSig[i]) return null;
    }

    final view = ByteData.sublistView(pngBytes);
    var offset = 8;
    var width = 0;
    var height = 0;
    var bpp = 0;
    final idat = BytesBuilder(copy: false);

    while (offset + 12 <= pngBytes.length) {
      final length = view.getUint32(offset, Endian.big);
      final type = view.getUint32(offset + 4, Endian.big);
      final dataStart = offset + 8;
      final dataEnd = dataStart + length;
      if (dataEnd + 4 > pngBytes.length) break;

      if (type == 0x49484452 && length >= 13) {
        // IHDR
        width = view.getUint32(dataStart, Endian.big);
        height = view.getUint32(dataStart + 4, Endian.big);
        final bitDepth = pngBytes[dataStart + 8];
        final colorType = pngBytes[dataStart + 9];
        final interlace = pngBytes[dataStart + 12];
        if (bitDepth != 8 || interlace != 0) return null;
        if (colorType == 2) {
          bpp = 3; // RGB
        } else if (colorType == 6) {
          bpp = 4; // RGBA
        } else {
          return null;
        }
      } else if (type == 0x49444154) {
        // IDAT
        idat.add(Uint8List.sublistView(pngBytes, dataStart, dataEnd));
      } else if (type == 0x49454E44) {
        // IEND
        break;
      }

      offset = dataEnd + 4;
    }

    if (width <= 0 || height <= 0 || bpp == 0) return null;
    final raw = zlib.decode(idat.takeBytes());
    final stride = width * bpp;
    if (raw.length < height * (stride + 1)) return null;

    var prevRow = Uint8List(stride);
    var currRow = Uint8List(stride);
    final grid = Float32List(targetSize * targetSize);

    final maxSrcX = width - 1;
    final maxSrcY = height - 1;
    final maxDst = targetSize > 1 ? targetSize - 1 : 1;
    var nextTargetY = 0;
    var nextSampleRow = 0;

    for (var y = 0; y < height; y++) {
      final rowOffset = y * (stride + 1);
      final filter = raw[rowOffset];
      _unfilterScanline(
        filter: filter,
        raw: raw,
        srcOffset: rowOffset + 1,
        prev: prevRow,
        curr: currRow,
        stride: stride,
        bpp: bpp,
      );

      while (nextTargetY < targetSize && y == nextSampleRow) {
        final gridRowStart = nextTargetY * targetSize;
        for (var tx = 0; tx < targetSize; tx++) {
          final sx = ((tx * maxSrcX) / maxDst).round().clamp(0, maxSrcX) * bpp;
          final r = currRow[sx];
          final g = currRow[sx + 1];
          final b = currRow[sx + 2];
          grid[gridRowStart + tx] =
              (r * 256.0 + g + b / 256.0) - 32768.0;
        }
        nextTargetY++;
        nextSampleRow =
            ((nextTargetY * maxSrcY) / maxDst).round().clamp(0, maxSrcY);
      }

      final tmp = prevRow;
      prevRow = currRow;
      currRow = tmp;
    }

    return grid;
  }

  static void _unfilterScanline({
    required int filter,
    required List<int> raw,
    required int srcOffset,
    required Uint8List prev,
    required Uint8List curr,
    required int stride,
    required int bpp,
  }) {
    switch (filter) {
      case 0: // None
        for (var i = 0; i < stride; i++) {
          curr[i] = raw[srcOffset + i];
        }
      case 1: // Sub
        for (var i = 0; i < stride; i++) {
          final left = i >= bpp ? curr[i - bpp] : 0;
          curr[i] = (raw[srcOffset + i] + left) & 0xFF;
        }
      case 2: // Up
        for (var i = 0; i < stride; i++) {
          curr[i] = (raw[srcOffset + i] + prev[i]) & 0xFF;
        }
      case 3: // Average
        for (var i = 0; i < stride; i++) {
          final left = i >= bpp ? curr[i - bpp] : 0;
          final up = prev[i];
          curr[i] = (raw[srcOffset + i] + ((left + up) >> 1)) & 0xFF;
        }
      case 4: // Paeth
        for (var i = 0; i < stride; i++) {
          final a = i >= bpp ? curr[i - bpp] : 0;
          final b = prev[i];
          final c = i >= bpp ? prev[i - bpp] : 0;
          curr[i] = (raw[srcOffset + i] + _paeth(a, b, c)) & 0xFF;
        }
      default:
        for (var i = 0; i < stride; i++) {
          curr[i] = raw[srcOffset + i];
        }
    }
  }

  static int _paeth(int a, int b, int c) {
    final p = a + b - c;
    final pa = (p - a).abs();
    final pb = (p - b).abs();
    final pc = (p - c).abs();
    if (pa <= pb && pa <= pc) return a;
    if (pb <= pc) return b;
    return c;
  }
}
