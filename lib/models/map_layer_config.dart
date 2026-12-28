// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:cime/enums/layer_type.dart';

/// Configuration immuable d'une couche cartographique.
final class MapLayerConfig {
  const MapLayerConfig({
    required this.type,
    required this.isVisible,
    this.opacity = 1.0,
  });

  final LayerType type;
  final bool isVisible;
  final double opacity;

  MapLayerConfig copyWith({
    bool? isVisible,
    double? opacity,
  }) {
    return MapLayerConfig(
      type: type,
      isVisible: isVisible ?? this.isVisible,
      opacity: (opacity ?? this.opacity).clamp(0.0, 1.0),
    );
  }
}
