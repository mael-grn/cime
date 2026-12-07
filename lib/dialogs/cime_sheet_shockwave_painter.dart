import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';

/// Géométrie partagée entre le clipper de révélation et le peintre de crête
/// afin que la popup soit révélée exactement au pixel près par l'onde de choc.
abstract final class CimeWaveGeometry {
  static const int _steps = 36;

  /// Calcule les points de l'arc organique ondulé partant du bas centré
  /// (`size.width / 2, size.height`) et couvrant strictement la popup à `t = 1`.
  static List<Offset> computeArcPoints(
    Size size, {
    required double progress,
    double radiusDelta = 0.0,
  }) {
    final origin = Offset(size.width * 0.5, size.height);
    final waveT = Curves.easeOutCubic.transform(progress.clamp(0.0, 1.0));
    final transient = math.sin(progress.clamp(0.0, 1.0) * math.pi);

    // Facteur 1.48 : garantit (1/1.48)² + (1/1.48)² ≈ 0.91 < 1 (couvre les coins)
    final targetRx = size.width * 0.5 * 1.48 + 16.0;
    final targetRy = size.height * 1.48 + 16.0;
    final rx = math.max(0.0, targetRx * waveT + radiusDelta);
    final ry = math.max(0.0, targetRy * waveT + radiusDelta);

    final rippleAmp = transient * (size.height * 0.085).clamp(10.0, 24.0);
    final phase = progress * math.pi * 2.6;

    final points = <Offset>[];
    for (var i = 0; i <= _steps; i++) {
      final frac = i / _steps;
      // De π (gauche) à 0 (droite) en passant par -π/2 (haut)
      final angle = math.pi + frac * math.pi;
      final ripple = math.sin(frac * math.pi * 3.0 + phase) * 0.65 +
          math.sin(frac * math.pi * 5.0 - phase * 1.2) * 0.35;
      final envelope = math.sin(frac * math.pi);
      final x = origin.dx + math.cos(angle) * (rx + ripple * rippleAmp * 0.55);
      final y =
          origin.dy + math.sin(angle) * (ry + ripple * rippleAmp * envelope);
      points.add(Offset(x, y));
    }
    return points;
  }

  /// Construit le chemin fermé du dôme qui révèle la popup.
  static Path buildRevealDomePath(Size size, double progress) {
    final pts = computeArcPoints(size, progress: progress);
    final path = Path()..moveTo(pts.first.dx, size.height + 4);
    for (final pt in pts) {
      path.lineTo(pt.dx, pt.dy);
    }
    path
      ..lineTo(pts.last.dx, size.height + 4)
      ..close();
    return path;
  }

  /// Construit l'arc ouvert de la crête d'onde.
  static Path buildCrestArcPath(Size size, double progress) {
    final pts = computeArcPoints(size, progress: progress);
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      path.lineTo(pts[i].dx, pts[i].dy);
    }
    return path;
  }

  /// Construit un ruban étroit centré sur la crête d'onde pour y confiner le bruit.
  static Path buildCrestRibbonPath(
    Size size, {
    required double progress,
    required double outerWidth,
    required double innerWidth,
  }) {
    final outer = computeArcPoints(
      size,
      progress: progress,
      radiusDelta: outerWidth,
    );
    final inner = computeArcPoints(
      size,
      progress: progress,
      radiusDelta: -innerWidth,
    );
    final path = Path()..moveTo(outer.first.dx, outer.first.dy);
    for (var i = 1; i < outer.length; i++) {
      path.lineTo(outer[i].dx, outer[i].dy);
    }
    for (var i = inner.length - 1; i >= 0; i--) {
      path.lineTo(inner[i].dx, inner[i].dy);
    }
    path.close();
    return path;
  }
}

/// Découpe la popup selon le front d'onde organique qui s'étend depuis le bas centré.
final class CimeWaveRevealClipper extends CustomClipper<Path> {
  const CimeWaveRevealClipper({required this.progress});

  final double progress;

  @override
  Path getClip(Size size) {
    if (progress >= 0.995) {
      return Path()..addRect(Offset.zero & size);
    }
    if (progress <= 0.002) {
      return Path();
    }
    return CimeWaveGeometry.buildRevealDomePath(size, progress);
  }

  @override
  bool shouldReclip(covariant CimeWaveRevealClipper oldClipper) {
    return oldClipper.progress != progress;
  }
}

/// Peint l'unique crête d'onde floue et bruitée qui accompagne exactement
/// le bord de révélation de la popup, strictement confinée à sa surface.
final class CimeSheetWaveCrestPainter extends CustomPainter {
  const CimeSheetWaveCrestPainter({
    required this.progress,
    required this.noiseImage,
  });

  final double progress;
  final ui.Image? noiseImage;

  static final Float64List _noiseMatrix = Float64List.fromList(const <double>[
    0.5, 0, 0, 0,
    0, 0.5, 0, 0,
    0, 0, 1, 0,
    0, 0, 0, 1,
  ]);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || progress <= 0.005 || progress >= 0.992) return;

    final transient = math.sin(progress * math.pi);
    if (transient <= 0.008) return;

    final arcPath = CimeWaveGeometry.buildCrestArcPath(size, progress);

    // 1. Halo glacier flou chevauchant exactement la frontière de révélation.
    canvas.drawPath(
      arcPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 20.0 * (0.35 + 0.65 * transient)
        ..strokeCap = StrokeCap.round
        ..color = AppColors.glacierBlue
            .withAlpha((transient * 135).round().clamp(0, 255))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 13),
    );

    // 2. Crête lumineuse blanche douce au cœur du front d'onde.
    canvas.drawPath(
      arcPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9.0 * transient
        ..strokeCap = StrokeCap.round
        ..color = AppColors.snowWhite
            .withAlpha((transient * 185).round().clamp(0, 255))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );

    // 3. Grain bruité fin confiné strictement au ruban de la vague.
    final img = noiseImage;
    if (img != null) {
      final ribbon = CimeWaveGeometry.buildCrestRibbonPath(
        size,
        progress: progress,
        outerWidth: 16.0 * transient,
        innerWidth: 26.0 * transient,
      );
      canvas.save();
      canvas.clipPath(ribbon);
      final shader = ui.ImageShader(
        img,
        ui.TileMode.repeated,
        ui.TileMode.repeated,
        _noiseMatrix,
      );
      canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = shader
          ..color = Color.fromARGB(
            (transient * 120).round().clamp(0, 255),
            255,
            255,
            255,
          ),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant CimeSheetWaveCrestPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.noiseImage != noiseImage;
  }
}
