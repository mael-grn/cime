// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_color_palettes.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/enums/app_color_palette.dart';

/// Icône dédiée Material You : badge festonné emblématique (8 lobes) divisé
/// en 3 zones reprenant les tons dynamiques réels du système (clair & sombre).
final class CimeMaterialYouIcon extends StatelessWidget {
  const CimeMaterialYouIcon({
    super.key,
    this.size = 20.0,
    this.borderColor,
  });

  final double size;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final spec = AppColorPalettes.of(AppColorPalette.materialYou);
    final outline = borderColor ??
        (isDark
            ? AppColors.pureWhite.withAlpha(0x55)
            : AppColors.inkBlack.withAlpha(0x30));

    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _MaterialYouBadgePainter(
          topColor: isDark ? spec.darkHighlight : spec.cobalt,
          bottomLeftColor: isDark ? spec.darkAccent : spec.deep,
          bottomRightColor: isDark ? spec.darkMist : spec.soft,
          borderColor: outline,
        ),
      ),
    );
  }
}

final class _MaterialYouBadgePainter extends CustomPainter {
  const _MaterialYouBadgePainter({
    required this.topColor,
    required this.bottomLeftColor,
    required this.bottomRightColor,
    required this.borderColor,
  });

  final Color topColor;
  final Color bottomLeftColor;
  final Color bottomRightColor;
  final Color borderColor;

  Path _buildScallopedPath(Size size) {
    final cx = size.width * 0.5;
    final cy = size.height * 0.5;
    final radius = math.min(cx, cy) - 0.8;
    const lobes = 8;
    const steps = 64;
    final path = Path();

    for (var i = 0; i <= steps; i++) {
      final theta = (i / steps) * math.pi * 2.0;
      final r = radius * (0.89 + 0.11 * math.cos(lobes * theta));
      final x = cx + r * math.cos(theta);
      final y = cy + r * math.sin(theta);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final path = _buildScallopedPath(size);
    final cx = size.width * 0.5;
    final cy = size.height * 0.5;

    canvas.save();
    canvas.clipPath(path);
    canvas.drawRect(
      Rect.fromLTRB(0, 0, size.width, cy),
      Paint()..color = topColor,
    );
    canvas.drawRect(
      Rect.fromLTRB(0, cy, cx, size.height),
      Paint()..color = bottomLeftColor,
    );
    canvas.drawRect(
      Rect.fromLTRB(cx, cy, size.width, size.height),
      Paint()..color = bottomRightColor,
    );
    canvas.restore();

    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = borderColor,
    );
  }

  @override
  bool shouldRepaint(covariant _MaterialYouBadgePainter oldDelegate) {
    return oldDelegate.topColor != topColor ||
        oldDelegate.bottomLeftColor != bottomLeftColor ||
        oldDelegate.bottomRightColor != bottomRightColor ||
        oldDelegate.borderColor != borderColor;
  }
}
