// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';

/// Surface flat unifiée (zéro bruit, zéro dégradé, zéro reflet, zéro ombre).
final class FrostedGlassSurface extends StatelessWidget {
  const FrostedGlassSurface({
    super.key,
    required this.borderRadius,
    required this.child,
    this.padding,
    this.topAlpha = 0xFF,
    this.bottomAlpha = 0xFF,
    this.noiseOpacity = 0.0,
    this.blurEnabled = false,
    this.blueSheen = false,
    this.softSheen = false,
    this.subtle = false,
    this.showBorder = false,
  });

  final BorderRadius borderRadius;
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final int topAlpha;
  final int bottomAlpha;
  final double noiseOpacity;
  final bool blurEnabled;
  final bool blueSheen;
  final bool softSheen;
  final bool subtle;
  final bool showBorder;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseColor = isDark ? AppColors.darkSurface : AppColors.pureWhite;

    return ClipRRect(
      borderRadius: borderRadius,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: borderRadius,
          color: baseColor.withAlpha(topAlpha),
        ),
        child: Padding(
          padding: padding ?? EdgeInsets.zero,
          child: child,
        ),
      ),
    );
  }
}

/// Conservé en no-op pour compatibilité des imports existants (design 100 % flat).
abstract final class NoiseTextureCache {
  static ui.Image? get cached => null;
  static ui.ImageShader? get shader => null;
  static Future<ui.Image?> load() async => null;
}
