// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter_test/flutter_test.dart';
import 'package:cime/controllers/settings_controller.dart';
import 'package:cime/enums/coordinate_format.dart';
import 'package:cime/enums/layer_type.dart';
import 'package:cime/enums/unit_system.dart';
import 'package:cime/utils/geo_utils.dart';

void main() {
  tearDown(() {
    GeoUtils.unitSystem = UnitSystem.metric;
    GeoUtils.coordinateFormat = CoordinateFormat.decimalDegrees;
  });

  test('SettingsController synchronise unités impériales et format DMS dans GeoUtils', () {
    final controller = SettingsController();

    expect(controller.unitSystem, UnitSystem.metric);
    expect(controller.coordinateFormat, CoordinateFormat.decimalDegrees);
    expect(GeoUtils.formatDistance(2500), '2.5 km');
    expect(GeoUtils.formatElevation(1000), '+1000 m');

    controller.setUnitSystem(UnitSystem.imperial);
    controller.setCoordinateFormat(CoordinateFormat.dms);

    expect(GeoUtils.formatDistance(1609.344), '1.00 mi');
    expect(GeoUtils.formatElevation(1000), '+3281 ft');
    expect(
      GeoUtils.formatCoordinates(45.8326, 6.8652),
      contains('45°49\''),
    );

    controller.setDefaultBaseLayer(LayerType.ortho);
    controller.setDefaultSlopesOpacity(0.8);
    controller.setCacheLimitMb(500);
    controller.setHapticsEnabled(false);
    controller.setAutoPauseEnabled(false);

    controller.resetToDefaults();
    expect(controller.unitSystem, UnitSystem.metric);
    expect(controller.coordinateFormat, CoordinateFormat.decimalDegrees);
    expect(controller.defaultBaseLayer, LayerType.planIgn);
    expect(controller.defaultSlopesOpacity, 0.55);
    expect(controller.cacheLimitMb, 300);
    expect(controller.hapticsEnabled, isTrue);
    expect(controller.autoPauseEnabled, isTrue);
  });
}
