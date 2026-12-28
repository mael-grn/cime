// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';

/// Décoration flat unifiée pour les surfaces et pilules principales
/// (`deepMidnightBlue` en clair, `darkAccentBlue` en sombre — zéro dégradé, zéro ombre).
abstract final class DeepBlueRelief {
  static Color colorFor(bool isDark) =>
      isDark ? AppColors.darkAccentBlue : AppColors.deepMidnightBlue;

  static BoxDecoration decoration({
    BorderRadius? borderRadius,
    BoxShape shape = BoxShape.rectangle,
    bool withShadow = false,
    bool isDark = false,
  }) {
    return BoxDecoration(
      shape: shape,
      borderRadius: shape == BoxShape.rectangle
          ? (borderRadius ?? BorderRadius.circular(AppDimensions.pillRadius))
          : null,
      color: colorFor(isDark),
    );
  }
}
