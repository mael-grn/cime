import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';

/// Peint l'onde de choc floue et bruitée qui part du bas centré de l'écran
/// et se propage en arc organique pour former la popup à l'ouverture (et se
/// rétracte à la fermeture).
final class CimeSheetShockwavePainter extends CustomPainter {
  const CimeSheetShockwavePainter({
    required this.progress,
    required this.bottomOriginOffset,
    required this.noiseImage,
  });

  /// Progression courbée de l'ouverture (`0.0` → `1.0`).
  final double progress;

  /// Décalage vertical depuis le bas de l'écran pour le point d'origine.
  final double bottomOriginOffset;

  /// Texture de grain GPU réutilisée depuis [NoiseTextureCache].
  final ui.Image? noiseImage;

  static final Float64List _noiseMatrix = Float64List.fromList(const <double>[
    0.5, 0, 0, 0,
    0, 0.5, 0, 0,
    0, 0, 1, 0,
    0, 0, 0, 1,
  ]);

  /// Construit un dôme organique ondulé rayonnant depuis le bas centré.
  Path _buildOrganicWaveDome({
    required Offset origin,
    required double radiusX,
    required double radiusY,
    required double rippleAmplitude,
    required double phase,
  }) {
    final path = Path();
    const steps = 28;
    for (var i = 0; i <= steps; i++) {
      final frac = i / steps;
      // Angle de π (gauche) à 0 (droite) en passant par -π/2 (haut)
      final angle = math.pi + frac * math.pi;
      final ripple = math.sin(frac * math.pi * 4.0 + phase) * 0.65 +
          math.sin(frac * math.pi * 7.0 - phase * 1.3) * 0.35;
      final edgeEnvelope = math.sin(frac * math.pi);
      final rx = radiusX + ripple * rippleAmplitude * edgeEnvelope;
      final ry = radiusY + ripple * rippleAmplitude * edgeEnvelope;
      final x = origin.dx + math.cos(angle) * rx;
      final y = origin.dy + math.sin(angle) * ry;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path
      ..lineTo(origin.dx + radiusX, origin.dy + 40)
      ..lineTo(origin.dx - radiusX, origin.dy + 40)
      ..close();
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || progress <= 0.002 || progress >= 0.996) return;

    final transient = math.sin(progress * math.pi);
    if (transient <= 0.005) return;

    final origin = Offset(size.width * 0.5, size.height - bottomOriginOffset);
    final waveT = Curves.easeOutCubic.transform(progress);
    final phase = progress * math.pi * 3.0;

    // 1. Onde de choc externe : anneau flou lumineux qui précède la popup.
    final outerRx = size.width * (0.12 + waveT * 0.88);
    final outerRy = size.height * (0.06 + waveT * 0.58);
    final outerPath = _buildOrganicWaveDome(
      origin: origin,
      radiusX: outerRx,
      radiusY: outerRy,
      rippleAmplitude: 14.0 * transient,
      phase: phase + 0.6,
    );
    final outerAlpha = ((1.0 - waveT * 0.65) * transient * 120).round().clamp(0, 255);
    canvas.drawPath(
      outerPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 24.0 * (0.4 + 0.6 * transient)
        ..color = AppColors.glacierBlue.withAlpha(outerAlpha)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
    );

    // 2. Nappe de brume floue et bruitée qui se propage pour matérialiser la carte.
    final mistRx = size.width * (0.08 + progress * 0.64);
    final mistRy = size.height * (0.05 + progress * 0.44);
    final mistPath = _buildOrganicWaveDome(
      origin: origin,
      radiusX: mistRx,
      radiusY: mistRy,
      rippleAmplitude: 11.0 * transient,
      phase: phase,
    );

    canvas.drawPath(
      mistPath,
      Paint()
        ..color = AppColors.iceMistBlue.withAlpha((transient * 130).round().clamp(0, 255))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
    );

    // Grain bruité confiné dans la vague en propagation.
    final img = noiseImage;
    if (img != null) {
      canvas.save();
      canvas.clipPath(mistPath);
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
          ..color = Color.fromARGB((transient * 95).round().clamp(0, 255), 255, 255, 255),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant CimeSheetShockwavePainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.bottomOriginOffset != bottomOriginOffset ||
        oldDelegate.noiseImage != noiseImage;
  }
}
