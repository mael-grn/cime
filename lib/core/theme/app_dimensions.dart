// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter/widgets.dart';

/// Espacements, rayons et dimensions strictement conformes à DESIGN.md.
abstract final class AppDimensions {
  static const double screenMargin = 20.0;
  static const double sectionGap = 24.0;
  static const double listItemGap = 16.0;
  static const double bentoGap = 10.0;

  static const double bentoRadius = 18.0;
  static const double bentoHeight = 100.0;
  static const double bentoPadding = 14.0;
  static const double bentoIconBox = 28.0;
  static const double bentoIconRadius = 8.0;
  static const double bentoIconSize = 16.0;

  static const double sheetTopRadius = 28.0;
  static const double pillRadius = 999.0;
  static const double buttonHeight = 56.0;
  static const double searchBarHeight = 40.0;

  static const double listIconBox = 44.0;
  static const double listIconRadius = 12.0;

  static const double frostedBlurSigma = 16.0;

  static const EdgeInsets horizontalScreenPadding = EdgeInsets.symmetric(
    horizontal: screenMargin,
  );
}
