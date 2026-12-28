// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter_test/flutter_test.dart';
import 'package:cime/controllers/map_state_controller.dart';
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/enums/layer_type.dart';
import 'package:cime/models/elevation_point.dart';

void main() {
  group('MapStateController', () {
    test('gère les couches de base et les pentes', () {
      final controller = MapStateController();

      expect(controller.baseLayer, LayerType.planIgn);
      controller.setBaseLayer(LayerType.ortho);
      expect(controller.baseLayer, LayerType.ortho);

      // Ignore une couche overlay passée en fond de carte
      controller.setBaseLayer(LayerType.slopes);
      expect(controller.baseLayer, LayerType.ortho);

      controller.setSlopesOpacity(1.5);
      expect(controller.slopesLayer.opacity, 1.0);

      controller.dispose();
    });

    test('ignore les micro-déplacements GPS < 2m pour économiser le CPU', () {
      final controller = MapStateController();
      var notifications = 0;
      controller.addListener(() => notifications++);

      controller.updatePosition(const ElevationPoint(lat: 45.9237, lng: 6.8694));
      controller.updatePosition(
        const ElevationPoint(lat: 45.923701, lng: 6.869401),
      );
      expect(notifications, 1);

      controller.updatePosition(const ElevationPoint(lat: 45.9245, lng: 6.8694));
      expect(notifications, 2);

      controller.dispose();
    });

    test('IgnConfig.isInFrance détecte correctement les coordonnées en France et hors limites', () {
      expect(IgnConfig.isInFrance(IgnConfig.defaultLat, IgnConfig.defaultLng), isTrue);
      expect(IgnConfig.isInFrance(42.0, 9.0), isTrue); // Corse
      expect(IgnConfig.isInFrance(37.422, -122.084), isFalse); // Californie
      expect(IgnConfig.isInFrance(52.52, 13.405), isFalse); // Berlin
    });
  });
}
