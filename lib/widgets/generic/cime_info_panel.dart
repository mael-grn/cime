// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';

/// Conteneur d'informations flat réutilisable (zéro dégradé, zéro bordure, zéro ombre).
final class CimeInfoPanel extends StatelessWidget {
  const CimeInfoPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    this.alignment,
    this.borderRadius = 24.0,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final AlignmentGeometry? alignment;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor =
        isDark ? AppColors.darkPillIdle : AppColors.pillIdleLight;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      padding: padding,
      alignment: alignment,
      child: child,
    );
  }
}
