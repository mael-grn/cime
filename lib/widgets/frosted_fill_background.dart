import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';

/// Remplissage fluide organique depuis la gauche en `Deep Midnight Blue` :
/// - Front d'onde sinusoïdal (non rectiligne) avec halo flouté + grain bruité
/// - Le bruit apparaît uniquement pendant la transition (`sin(t * π)`) puis
///   s'estompe totalement pour laisser un bleu nuit parfaitement lisse une fois sélectionné.
final class FrostedFillBackground extends StatefulWidget {
  const FrostedFillBackground({
    super.key,
    required this.isActive,
    this.duration = const Duration(milliseconds: 460),
    this.curve = AppAnimations.appleCurve,
  });

  final bool isActive;
  final Duration duration;
  final Curve curve;

  @override
  State<FrostedFillBackground> createState() => _FrostedFillBackgroundState();
}

final class _FrostedFillBackgroundState extends State<FrostedFillBackground> {
  ui.Image? _noiseImage;

  @override
  void initState() {
    super.initState();
    final cached = NoiseTextureCache.cached;
    if (cached != null) {
      _noiseImage = cached;
    } else {
      NoiseTextureCache.load().then((img) {
        if (mounted) {
          setState(() => _noiseImage = img);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: widget.isActive ? 1.0 : 0.0),
      duration: widget.duration,
      curve: widget.curve,
      builder: (context, progress, _) {
        if (progress <= 0.001) return const SizedBox.shrink();
        return CustomPaint(
          painter: _FluidNoisyFillPainter(
            progress: progress,
            noiseImage: _noiseImage,
          ),
        );
      },
    );
  }
}

final class _FluidNoisyFillPainter extends CustomPainter {
  const _FluidNoisyFillPainter({
    required this.progress,
    required this.noiseImage,
  });

  final double progress;
  final ui.Image? noiseImage;

  /// Construit un chemin fluide à front d'onde organique depuis le bord gauche.
  Path _buildFluidWavePath(
    Size size, {
    required double baseX,
    required double amplitude,
    required double phase,
  }) {
    final path = Path()..moveTo(-16, 0);
    const steps = 16;

    for (var i = 0; i <= steps; i++) {
      final frac = i / steps;
      final y = frac * size.height;
      final wave = math.sin(frac * math.pi * 2.1 + phase) * 0.65 +
          math.sin(frac * math.pi * 3.7 - phase * 1.4) * 0.35;
      final x = (baseX + wave * amplitude).clamp(-16.0, size.width + 24.0);
      if (i == 0) {
        path.lineTo(x, 0);
      } else {
        path.lineTo(x, y);
      }
    }

    path
      ..lineTo(-16, size.height)
      ..close();
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    // État sélectionné stabilisé : bleu nuit pur et lisse, zéro bruit.
    if (progress >= 0.995) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = AppColors.deepMidnightBlue,
      );
      return;
    }

    // Intensité en cloche (0 aux extrémités, pic au milieu de la transition).
    final transient = math.sin(progress * math.pi);
    final amplitude = transient * (size.height * 0.30).clamp(8.0, 18.0);
    final phase = progress * math.pi * 3.2;

    // 1. Vague avant floutée + bruitée (précède le fluide principal et s'estompe).
    final mistBaseX = -10.0 + (size.width + 28.0) * (progress * 1.12).clamp(0.0, 1.0);
    final mistPath = _buildFluidWavePath(
      size,
      baseX: mistBaseX,
      amplitude: amplitude * 1.25,
      phase: phase + 0.8,
    );

    canvas.drawPath(
      mistPath,
      Paint()
        ..color = Color.fromARGB((transient * 135).round(), 29, 78, 158)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 11),
    );

    final img = noiseImage;
    if (img != null && transient > 0.02) {
      canvas.save();
      canvas.clipPath(mistPath);
      final noiseShader = ui.ImageShader(
        img,
        ui.TileMode.repeated,
        ui.TileMode.repeated,
        Float64List.fromList(const <double>[
          0.5, 0, 0, 0,
          0, 0.5, 0, 0,
          0, 0, 1, 0,
          0, 0, 0, 1,
        ]),
      );
      canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = noiseShader
          ..color = Color.fromARGB((transient * 72).round(), 255, 255, 255)
          ..blendMode = BlendMode.srcOver,
      );
      canvas.restore();
    }

    // 2. Corps fluide principal Deep Midnight Blue (doux pendant le flux).
    final bodyBaseX = -14.0 + (size.width + 32.0) * progress;
    final bodyPath = _buildFluidWavePath(
      size,
      baseX: bodyBaseX,
      amplitude: amplitude,
      phase: phase,
    );

    canvas.drawPath(
      bodyPath,
      Paint()
        ..color = AppColors.deepMidnightBlue
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, transient * 4.5),
    );
  }

  @override
  bool shouldRepaint(covariant _FluidNoisyFillPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.noiseImage != noiseImage;
  }
}
