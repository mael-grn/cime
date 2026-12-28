// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/models/track.dart';
import 'package:cime/widgets/specific/map/ski_resort_canvas_painter.dart';

/// Surélève avec transition douce (ombre au sol + décalage vertical + pointillés blancs)
/// le tracé GPX ou l'activité actuellement sélectionné sur la carte.
final class ElevatedTrackOverlay extends StatefulWidget {
  const ElevatedTrackOverlay({
    super.key,
    required this.highlightedTrack,
  });

  final Track? highlightedTrack;

  @override
  State<ElevatedTrackOverlay> createState() => _ElevatedTrackOverlayState();
}

final class _ElevatedTrackOverlayState extends State<ElevatedTrackOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Track? _rendered;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      reverseDuration: const Duration(milliseconds: 190),
      value: widget.highlightedTrack != null ? 1.0 : 0.0,
    );
    _rendered = widget.highlightedTrack;
  }

  @override
  void didUpdateWidget(covariant ElevatedTrackOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = widget.highlightedTrack;
    if (next != oldWidget.highlightedTrack) {
      if (next != null) {
        _rendered = next;
        _controller.forward(from: 0.0);
      } else {
        _controller.reverse();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final camera = MapCamera.of(context);
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final track = _rendered;
        if (track == null || _controller.value <= 0.001) {
          return const SizedBox.shrink();
        }
        return IgnorePointer(
          child: CustomPaint(
            size: Size.infinite,
            painter: _ElevatedTrackPainter(
              camera: camera,
              track: track,
              t: Curves.easeOutCubic.transform(_controller.value),
            ),
          ),
        );
      },
    );
  }
}

final class _ElevatedTrackPainter extends CustomPainter {
  const _ElevatedTrackPainter({
    required this.camera,
    required this.track,
    required this.t,
  });

  final MapCamera camera;
  final Track track;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    if (track.points.length < 2) return;
    final pts = <Offset>[
      for (final p in track.points)
        camera.latLngToScreenOffset(LatLng(p.lat, p.lng)),
    ];

    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      path.lineTo(pts[i].dx, pts[i].dy);
    }

    final dashed = Path();
    SkiResortCanvasPainter.appendDashedPolyline(dashed, pts, 5.0, 6.0);

    final baseWidth = 5.5 + 1.5 * t;
    final trackColor = track.isActivity
        ? AppColors.deepMidnightBlue
        : AppColors.electricCobalt;

    // 1. Ombre portée nette au sol (identique aux pistes surélevées)
    canvas.save();
    canvas.translate(0, 3.5 * t);
    canvas.drawPath(
      path,
      Paint()
        ..color = Color.fromRGBO(14, 19, 26, 0.26 * t)
        ..style = PaintingStyle.stroke
        ..strokeWidth = baseWidth + 1.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true,
    );
    canvas.restore();

    // 2. Tracé surélevé + pointillés blancs à l'intérieur
    canvas.save();
    canvas.translate(0, -5.0 * t);
    canvas.drawPath(
      path,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = baseWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true,
    );
    canvas.drawPath(
      dashed,
      Paint()
        ..color = AppColors.pureWhite.withAlpha(235)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0 + 0.3 * t
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ElevatedTrackPainter oldDelegate) =>
      oldDelegate.t != t ||
      oldDelegate.track.id != track.id ||
      oldDelegate.camera != camera;
}
