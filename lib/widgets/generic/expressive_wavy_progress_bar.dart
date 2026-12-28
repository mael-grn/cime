// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';

/// Barre de progression Material 3 Expressive ondulée (« qui gigote »),
/// fluide et continue, avec phase animée et piste restante plane.
final class ExpressiveWavyProgressBar extends StatefulWidget {
  const ExpressiveWavyProgressBar({
    super.key,
    required this.progress,
    required this.activeColor,
    required this.trackColor,
    this.height = 12.0,
  });

  /// Progression dans `[0.0 .. 1.0]`.
  final double progress;
  final Color activeColor;
  final Color trackColor;
  final double height;

  @override
  State<ExpressiveWavyProgressBar> createState() =>
      _ExpressiveWavyProgressBarState();
}

final class _ExpressiveWavyProgressBarState
    extends State<ExpressiveWavyProgressBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _phaseCtrl;

  @override
  void initState() {
    super.initState();
    _phaseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1150),
    )..repeat();
  }

  @override
  void dispose() {
    _phaseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final target = widget.progress.clamp(0.0, 1.0);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: target),
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      builder: (context, smoothProgress, _) {
        return AnimatedBuilder(
          animation: _phaseCtrl,
          builder: (context, _) {
            return SizedBox(
              height: widget.height,
              width: double.infinity,
              child: CustomPaint(
                painter: _WavyTrackPainter(
                  progress: smoothProgress,
                  phase: _phaseCtrl.value * math.pi * 2.0,
                  activeColor: widget.activeColor,
                  trackColor: widget.trackColor,
                ),
              ),
            );
          },
        );
      },
    );
  }
}

final class _WavyTrackPainter extends CustomPainter {
  const _WavyTrackPainter({
    required this.progress,
    required this.phase,
    required this.activeColor,
    required this.trackColor,
  });

  final double progress;
  final double phase;
  final Color activeColor;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final midY = size.height * 0.5;
    final strokeW = (size.height * 0.36).clamp(3.2, 5.2);
    final pad = strokeW * 0.5;
    final usableW = math.max(0.0, size.width - strokeW);
    final splitX = pad + usableW * progress;
    final amplitude = (size.height * 0.28).clamp(2.0, 4.0);
    const wavelength = 24.0;
    const gap = 8.0;

    // Piste restante plane à droite.
    final trackStartX = math.min(size.width - pad, splitX + (progress > 0.02 ? gap : 0.0));
    if (trackStartX < size.width - pad) {
      final trackPaint = Paint()
        ..color = trackColor
        ..strokeWidth = strokeW
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      canvas.drawLine(
        Offset(trackStartX, midY),
        Offset(size.width - pad, midY),
        trackPaint,
      );
    }

    // Partie active ondulée (Material 3 Expressive).
    if (progress <= 0.005) return;
    final activePath = Path();
    const step = 2.0;
    var first = true;
    for (var x = pad; x <= splitX; x += step) {
      // Atténue doucement l'amplitude aux deux extrémités pour des bouts propres.
      final endFade = math.min(
        ((x - pad) / 10.0).clamp(0.0, 1.0),
        ((splitX - x) / 10.0).clamp(0.0, 1.0),
      );
      final y = midY +
          math.sin((x / wavelength) * math.pi * 2.0 - phase) *
              amplitude *
              endFade;
      if (first) {
        activePath.moveTo(x, y);
        first = false;
      } else {
        activePath.lineTo(x, y);
      }
    }
    if (first) {
      activePath.moveTo(pad, midY);
      activePath.lineTo(splitX, midY);
    }

    final activePaint = Paint()
      ..color = activeColor
      ..strokeWidth = strokeW
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    canvas.drawPath(activePath, activePaint);
  }

  @override
  bool shouldRepaint(covariant _WavyTrackPainter old) =>
      old.progress != progress ||
      old.phase != phase ||
      old.activeColor != activeColor ||
      old.trackColor != trackColor;
}
