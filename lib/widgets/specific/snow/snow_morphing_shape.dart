// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/models/snow_timeline_event.dart';
import 'package:cime/widgets/generic/deep_blue_relief.dart';

/// Grande forme Material 3 Expressive de couleur primaire, ancrée au centre,
/// qui se métamorphose et tourne en continu au fil du scroll horizontal.
final class SnowMorphingShape extends StatelessWidget {
  const SnowMorphingShape({
    super.key,
    required this.events,
    required this.page,
    required this.bareThresholdCm,
    required this.selectedHour,
  });

  final List<SnowTimelineEvent> events;
  final double page;
  final double bareThresholdCm;
  final int selectedHour;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fillColor = DeepBlueRelief.colorFor(isDark);
    const onPrimary = AppColors.pureWhite;
    final onPrimarySub = AppColors.pureWhite.withAlpha(0xCC);

    final maxIdx = events.length - 1;
    final clamped = page.clamp(0.0, maxIdx.toDouble());
    final idxA = clamped.floor();
    final idxB = math.min(idxA + 1, maxIdx);
    final t = clamped - idxA;

    final eventA = events[idxA];
    final eventB = events[idxB];
    final activeEvent = t < 0.5 ? eventA : eventB;
    final snapA = eventA.snapshotForHour(selectedHour);
    final snapB = eventB.snapshotForHour(selectedHour);
    final activeSnap = t < 0.5 ? snapA : snapB;

    final depthA = snapA?.depthCm ?? eventA.depthAfterCm;
    final depthB = snapB?.depthCm ?? eventB.depthAfterCm;
    final depthCm = depthA + (depthB - depthA) * t;
    final depthLabel =
        depthCm >= bareThresholdCm ? '${depthCm.round()} cm' : 'Sol nu';
    final qualityLabel = (activeSnap?.quality ?? activeEvent.qualityAfter).label;

    final textOpacity = (1.0 - (0.5 - (t - 0.5).abs()) * 0.7).clamp(0.55, 1.0);
    final shapeA = (maxIdx - idxA) % 5;
    final shapeB = (maxIdx - idxB) % 5;

    return SizedBox(
      width: 312,
      height: 312,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          Positioned.fill(
            child: CustomPaint(
              painter: _SnowMorphingPainter(
                fromShape: shapeA,
                toShape: shapeB,
                t: t,
                rotation: clamped * math.pi,
                fillColor: fillColor,
              ),
            ),
          ),
          Opacity(
            opacity: textOpacity,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  activeSnap?.weather.icon ?? _iconForEvent(activeEvent.type),
                  size: 32,
                  color: onPrimary,
                ),
                const SizedBox(height: 6),
                Text(
                  depthLabel,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 54,
                    height: 1.05,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -1.8,
                    color: onPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  qualityLabel,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: onPrimarySub,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static IconData _iconForEvent(SnowTimelineEventType type) => switch (type) {
        SnowTimelineEventType.snowfall => Icons.ac_unit_rounded,
        SnowTimelineEventType.windEvent => Icons.air_rounded,
        SnowTimelineEventType.meltCycle => Icons.wb_sunny_outlined,
        SnowTimelineEventType.refreezeCrust => Icons.thermostat_rounded,
        SnowTimelineEventType.rainOnSnow => Icons.water_drop_outlined,
        SnowTimelineEventType.qualityShift => Icons.terrain_rounded,
        SnowTimelineEventType.currentState => Icons.bedtime_outlined,
      };
}

final class _SnowMorphingPainter extends CustomPainter {
  const _SnowMorphingPainter({
    required this.fromShape,
    required this.toShape,
    required this.t,
    required this.rotation,
    required this.fillColor,
  });

  final int fromShape;
  final int toShape;
  final double t;
  final double rotation;
  final Color fillColor;

  static const int _samples = 120;

  /// 5 silhouettes M3 Expressive bien distinctes dès la première transition.
  static double _shapeRadius(int shape, double theta) {
    return switch (shape % 5) {
      0 => 0.98, // Cercle classique
      1 => 0.89 + 0.13 * math.cos(4.0 * theta), // Trèfle 4 lobes
      2 => 0.91 + 0.095 * math.cos(6.0 * theta), // Cookie 6 lobes
      3 => 0.90 + 0.125 * math.cos(3.0 * theta), // 3 lobes doux
      _ => 0.93 + 0.075 * math.cos(8.0 * theta), // Fleur 8 lobes
    };
  }

  Path _buildPath(Offset center, double baseRadius) {
    final path = Path();
    for (var i = 0; i <= _samples; i++) {
      final theta = (i / _samples) * math.pi * 2.0;
      final rA = _shapeRadius(fromShape, theta);
      final rB = _shapeRadius(toShape, theta);
      final r = baseRadius * (rA + (rB - rA) * t);
      final angle = theta + rotation;
      final x = center.dx + r * math.cos(angle);
      final y = center.dy + r * math.sin(angle);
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
    final center = Offset(size.width * 0.5, size.height * 0.5);
    final baseRadius = size.shortestSide * 0.47;
    final mainPath = _buildPath(center, baseRadius);
    canvas.drawPath(mainPath, Paint()..color = fillColor);
  }

  @override
  bool shouldRepaint(covariant _SnowMorphingPainter oldDelegate) =>
      oldDelegate.t != t ||
      oldDelegate.rotation != rotation ||
      oldDelegate.fromShape != fromShape ||
      oldDelegate.toShape != toShape ||
      oldDelegate.fillColor != fillColor;
}
