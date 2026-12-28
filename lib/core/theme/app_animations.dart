// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter/animation.dart';
import 'package:flutter/physics.dart';

/// Courbes et ressorts d'animation globaux de Cime (Material 3 Expressive).
abstract final class AppAnimations {
  static const Curve appleCurve = Cubic(0.22, 1.0, 0.36, 1.0);
  static const Curve appleReverseCurve = FlippedCurve(appleCurve);

  /// Material 3 Expressive — Spatial springs (légèrement élastiques avec overshoot).
  static const SpringDescription expressiveFastSpatial = SpringDescription(
    mass: 1.0,
    stiffness: 800.0,
    damping: 34.0,
  );
  static const SpringDescription expressiveDefaultSpatial = SpringDescription(
    mass: 1.0,
    stiffness: 380.0,
    damping: 26.0,
  );
  static const Curve expressiveSpringCurve = Curves.easeOutBack;
  static const Duration expressiveFastDuration = Duration(milliseconds: 220);
  static const Duration expressiveDefaultDuration = Duration(milliseconds: 360);
}
