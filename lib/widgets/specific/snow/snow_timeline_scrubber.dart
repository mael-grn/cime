// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/widgets/generic/deep_blue_relief.dart';

/// Indicateur interactif par points en bas de l'écran, synchronisé en continu
/// avec le scroll horizontal (tap + glisser fluide avec retour haptique).
final class SnowTimelineScrubber extends StatelessWidget {
  const SnowTimelineScrubber({
    super.key,
    required this.itemCount,
    required this.page,
    required this.barHeights,
    required this.onScrubPage,
    required this.onJumpToIndex,
  });

  final int itemCount;
  final double page;
  final List<double> barHeights;
  final ValueChanged<double> onScrubPage;
  final ValueChanged<int> onJumpToIndex;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final activeColor = DeepBlueRelief.colorFor(isDark);
    final idleColor = AppColors.secondaryText(isDark).withAlpha(0x45);

    if (itemCount <= 1) {
      return SizedBox(height: bottomInset + 24);
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(24, 8, 24, bottomInset + 20),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          void handleDx(double dx) {
            if (w <= 0) return;
            final f = (dx / w).clamp(0.0, 1.0);
            onScrubPage(f * (itemCount - 1));
          }

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) {
              if (w <= 0) return;
              final idx = ((d.localPosition.dx / w).clamp(0.0, 1.0) *
                      (itemCount - 1))
                  .round();
              CimeHaptics.selection();
              onJumpToIndex(idx);
            },
            onHorizontalDragStart: (d) => handleDx(d.localPosition.dx),
            onHorizontalDragUpdate: (d) => handleDx(d.localPosition.dx),
            child: SizedBox(
              height: 36,
              width: double.infinity,
              child: CustomPaint(
                painter: _DotsTimelinePainter(
                  itemCount: itemCount,
                  page: page,
                  activeColor: activeColor,
                  idleColor: idleColor,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

final class _DotsTimelinePainter extends CustomPainter {
  const _DotsTimelinePainter({
    required this.itemCount,
    required this.page,
    required this.activeColor,
    required this.idleColor,
  });

  final int itemCount;
  final double page;
  final Color activeColor;
  final Color idleColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (itemCount < 2 || size.isEmpty) return;
    const dotSpacing = 18.0;
    final totalW = (itemCount - 1) * dotSpacing;
    final startX = (size.width - totalW) * 0.5;
    final centerY = size.height * 0.5;

    for (var i = 0; i < itemCount; i++) {
      final dist = (i - page).abs();
      final focus = math.max(0.0, 1.0 - dist).clamp(0.0, 1.0);
      final radius = 3.5 + 2.5 * focus;
      final color = Color.lerp(idleColor, activeColor, focus) ?? idleColor;
      final cx = startX + i * dotSpacing;
      canvas.drawCircle(Offset(cx, centerY), radius, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _DotsTimelinePainter oldDelegate) =>
      oldDelegate.page != page ||
      oldDelegate.itemCount != itemCount ||
      oldDelegate.activeColor != activeColor ||
      oldDelegate.idleColor != idleColor;
}
