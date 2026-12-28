// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:cime/enums/layer_type.dart';

/// Suit les tuiles de fond opaques effectivement décodées (L1/L2/réseau)
/// afin de savoir en O(1) si la totalité de l'écran carte courant est couverte.
final class BaseTileCoverageTracker extends ChangeNotifier {
  BaseTileCoverageTracker._();

  static final BaseTileCoverageTracker instance = BaseTileCoverageTracker._();

  static const int _maxEntries = 500;

  final LinkedHashSet<String> _loadedKeys = LinkedHashSet<String>();
  final Map<LayerType, int> _lastZoom = <LayerType, int>{};

  static String _keyOf(LayerType layer, int z, int x, int y) =>
      '${layer.id}/$z/$x/$y';

  void recordRequestedZoom(LayerType layer, int z) {
    if (layer.isOverlay) return;
    _lastZoom[layer] = z;
  }

  void markOpaqueLoaded(LayerType layer, int z, int x, int y) {
    if (layer.isOverlay) return;
    final key = _keyOf(layer, z, x, y);
    final existed = _loadedKeys.remove(key);
    _loadedKeys.add(key);
    while (_loadedKeys.length > _maxEntries) {
      _loadedKeys.remove(_loadedKeys.first);
    }
    if (!existed) {
      notifyListeners();
    }
  }

  void markMissing(LayerType layer, int z, int x, int y) {
    if (layer.isOverlay) return;
    final removed = _loadedKeys.remove(_keyOf(layer, z, x, y));
    if (removed) {
      notifyListeners();
    }
  }

  void clear() {
    final hadData = _loadedKeys.isNotEmpty || _lastZoom.isNotEmpty;
    _loadedKeys.clear();
    _lastZoom.clear();
    if (hadData) {
      notifyListeners();
    }
  }

  /// Retourne `true` uniquement si toutes les tuiles couvrant [bounds] au niveau
  /// de zoom actif sont déjà chargées de façon opaque.
  bool isViewportFullyCovered({
    required LayerType layer,
    required LatLngBounds bounds,
    required double cameraZoom,
    int maxNativeZoom = 17,
  }) {
    final clampedZoom = cameraZoom.clamp(0.0, maxNativeZoom.toDouble());
    final trackedZ = _lastZoom[layer];
    final z = (trackedZ != null && (trackedZ - clampedZoom).abs() <= 0.65)
        ? trackedZ
        : clampedZoom.floor();

    final n = 1 << z;
    final minX = _lngToTileX(bounds.west, n);
    final maxX = _lngToTileX(bounds.east, n);
    final minY = _latToTileY(bounds.north, n);
    final maxY = _latToTileY(bounds.south, n);

    final countX = maxX - minX + 1;
    final countY = maxY - minY + 1;
    if (countX <= 0 || countY <= 0 || countX * countY > 120) {
      return false;
    }

    for (var x = minX; x <= maxX; x++) {
      for (var y = minY; y <= maxY; y++) {
        if (!_loadedKeys.contains(_keyOf(layer, z, x, y))) {
          return false;
        }
      }
    }
    return true;
  }

  static int _lngToTileX(double lng, int n) {
    final raw = ((lng + 180.0) / 360.0 * n).floor();
    return raw.clamp(0, n - 1);
  }

  static int _latToTileY(double lat, int n) {
    final clampedLat = lat.clamp(-85.05112878, 85.05112878);
    final rad = clampedLat * math.pi / 180.0;
    final merc = math.log(math.tan(rad) + 1.0 / math.cos(rad));
    final raw = ((1.0 - merc / math.pi) * 0.5 * n).floor();
    return raw.clamp(0, n - 1);
  }
}
