import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/models/elevation_point.dart';

/// Dessine uniquement la silhouette géométrique d'un tracé GPS (sans fond de carte),
/// normalisée et centrée en conservant ses proportions réelles.
final class TrackShapeMiniature extends StatelessWidget {
  const TrackShapeMiniature({
    super.key,
    required this.points,
    this.width = 34,
    this.height = 28,
    this.color = AppColors.electricCobalt,
    this.strokeWidth = 2.0,
  });

  final List<ElevationPoint> points;
  final double width;
  final double height;
  final Color color;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        painter: _TrackShapePainter(
          points: points,
          color: color,
          strokeWidth: strokeWidth,
        ),
      ),
    );
  }
}

final class _TrackShapePainter extends CustomPainter {
  const _TrackShapePainter({
    required this.points,
    required this.color,
    required this.strokeWidth,
  });

  final List<ElevationPoint> points;
  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    const pad = 3.5;
    final drawW = math.max(1.0, size.width - pad * 2);
    final drawH = math.max(1.0, size.height - pad * 2);

    if (points.isEmpty) {
      // Silhouette minimaliste discrète si aucun point GPS n'a été capturé
      final paint = Paint()
        ..color = color.withAlpha(90)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      final path = Path()
        ..moveTo(pad, size.height * 0.72)
        ..quadraticBezierTo(
          size.width * 0.42,
          size.height * 0.25,
          size.width - pad,
          size.height * 0.38,
        );
      canvas.drawPath(path, paint);
      return;
    }

    if (points.length == 1) {
      canvas.drawCircle(
        Offset(size.width * 0.5, size.height * 0.5),
        3.0,
        Paint()..color = color,
      );
      return;
    }

    // Projection locale corrigée par cos(latitude moyenne) pour préserver les proportions
    final meanLatRad =
        (points.fold<double>(0, (s, p) => s + p.lat) / points.length) *
            math.pi /
            180.0;
    final lngScale = math.cos(meanLatRad).abs().clamp(0.2, 1.0);

    var minX = double.infinity;
    var maxX = double.negativeInfinity;
    var minY = double.infinity;
    var maxY = double.negativeInfinity;

    for (final p in points) {
      final x = p.lng * lngScale;
      final y = p.lat;
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
    }

    final spanX = maxX - minX;
    final spanY = maxY - minY;
    if (spanX < 1e-7 && spanY < 1e-7) {
      canvas.drawCircle(
        Offset(size.width * 0.5, size.height * 0.5),
        3.0,
        Paint()..color = color,
      );
      return;
    }

    final scale = math.min(
      spanX > 1e-7 ? drawW / spanX : double.infinity,
      spanY > 1e-7 ? drawH / spanY : double.infinity,
    );
    final projectedW = spanX * scale;
    final projectedH = spanY * scale;
    final offsetX = pad + (drawW - projectedW) * 0.5;
    final offsetY = pad + (drawH - projectedH) * 0.5;

    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final px = offsetX + (points[i].lng * lngScale - minX) * scale;
      // Nord vers le haut : inverser l'axe Y
      final py = offsetY + (maxY - points[i].lat) * scale;
      if (i == 0) {
        path.moveTo(px, py);
      } else {
        path.lineTo(px, py);
      }
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _TrackShapePainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.color != color ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
