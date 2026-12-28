// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:cime/core/provider/base_tile_coverage_tracker.dart';
import 'package:cime/enums/layer_type.dart';

void main() {
  setUp(() {
    BaseTileCoverageTracker.instance.clear();
  });

  test('reports fully covered only when every visible tile is opaque-loaded',
      () {
    final tracker = BaseTileCoverageTracker.instance;
    // Petit rectangle autour de Chamonix à z=12 (tuile x=2126, y=1458).
    final bounds = LatLngBounds(
      const LatLng(45.920, 6.865),
      const LatLng(45.925, 6.872),
    );

    tracker.recordRequestedZoom(LayerType.planIgn, 12);
    expect(
      tracker.isViewportFullyCovered(
        layer: LayerType.planIgn,
        bounds: bounds,
        cameraZoom: 12.0,
      ),
      isFalse,
    );

    tracker.markOpaqueLoaded(LayerType.planIgn, 12, 2126, 1458);
    expect(
      tracker.isViewportFullyCovered(
        layer: LayerType.planIgn,
        bounds: bounds,
        cameraZoom: 12.0,
      ),
      isTrue,
    );

    tracker.markMissing(LayerType.planIgn, 12, 2126, 1458);
    expect(
      tracker.isViewportFullyCovered(
        layer: LayerType.planIgn,
        bounds: bounds,
        cameraZoom: 12.0,
      ),
      isFalse,
    );
  });
}
