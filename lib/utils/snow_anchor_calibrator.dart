// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:cime/models/snow_profile.dart';
import 'package:cime/models/weather_hour.dart';
import 'package:cime/services/snow_algorithm.dart';

/// Façade de compatibilité déléguant le recalage multi-altitudes PAVA à [SnowAlgorithm].
abstract final class SnowAnchorCalibrator {
  static List<SnowProfile> calibrate({
    required List<SnowProfile> rawProfiles,
    required List<SnowAnchorPoint> anchors,
    double bareSnowThresholdCm = 5.0,
  }) {
    return SnowAlgorithm.calibrateAnchors(
      rawProfiles: rawProfiles,
      anchors: anchors,
      bareSnowThresholdCm: bareSnowThresholdCm,
    );
  }
}
