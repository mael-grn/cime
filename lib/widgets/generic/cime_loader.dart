// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';

/// Indicateur de chargement officiel **Material 3 Expressive** :
/// forme organique en rotation qui se morphose par ressorts successifs entre
/// 4 silhouettes expressives (Soft Burst 8 lobes → Trèfle 4 lobes → Cookie 6 lobes → Squircle).
final class CimeLoader extends StatefulWidget {
  const CimeLoader({
    super.key,
    this.size = 28.0,
    this.color,
    this.contained = false,
  });

  final double size;
  final Color? color;
  final bool contained;

  @override
  State<CimeLoader> createState() => _CimeLoaderState();
}

final class _CimeLoaderState extends State<CimeLoader>
    with SingleTickerProviderStateMixin {
  static const int _shapeCount = 4;

  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effectiveColor =
        widget.color ?? (isDark ? AppColors.snowWhite : AppColors.deepMidnightBlue);

    final spinner = AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final scaled = _controller.value * _shapeCount;
        final stage = scaled.floor() % _shapeCount;
        final localT = scaled - scaled.floor();
        final eased = Curves.easeOutBack.transform(localT.clamp(0.0, 1.0));
        final rotation = (stage + eased) * (math.pi / 2.0);

        return CustomPaint(
          size: Size.square(widget.size),
          painter: _M3ExpressiveShapePainter(
            fromShape: stage,
            toShape: (stage + 1) % _shapeCount,
            morphT: eased,
            rotationRad: rotation,
            color: effectiveColor,
          ),
        );
      },
    );

    if (!widget.contained) return spinner;
    return Container(
      width: widget.size * 1.65,
      height: widget.size * 1.65,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkPillIdle : AppColors.pillIdleLight,
        shape: BoxShape.circle,
      ),
      child: spinner,
    );
  }
}

final class _M3ExpressiveShapePainter extends CustomPainter {
  const _M3ExpressiveShapePainter({
    required this.fromShape,
    required this.toShape,
    required this.morphT,
    required this.rotationRad,
    required this.color,
  });

  final int fromShape;
  final int toShape;
  final double morphT;
  final double rotationRad;
  final Color color;

  static const int _segments = 64;

  static double _radiusFor(int shape, double theta) {
    return switch (shape) {
      0 => 0.84 + 0.16 * math.cos(8.0 * theta), // Soft Burst (8 lobes)
      1 => 0.78 + 0.22 * math.cos(4.0 * theta), // Clover (4 lobes)
      2 => 0.84 + 0.16 * math.cos(6.0 * theta), // Scalloped Cookie (6 lobes)
      _ => 0.88 + 0.11 * math.cos(4.0 * theta + math.pi / 4.0), // Squircle
    };
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final baseR = size.shortestSide * 0.48;
    final path = Path();

    for (var i = 0; i <= _segments; i++) {
      final theta = (i / _segments) * math.pi * 2.0;
      final r0 = _radiusFor(fromShape, theta);
      final r1 = _radiusFor(toShape, theta);
      final r = (r0 + (r1 - r0) * morphT) * baseR;
      final angle = theta + rotationRad;
      final pt = Offset(
        center.dx + r * math.cos(angle),
        center.dy + r * math.sin(angle),
      );
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    path.close();

    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(covariant _M3ExpressiveShapePainter oldDelegate) {
    return oldDelegate.fromShape != fromShape ||
        oldDelegate.toShape != toShape ||
        oldDelegate.morphT != morphT ||
        oldDelegate.rotationRad != rotationRad ||
        oldDelegate.color != color;
  }
}
