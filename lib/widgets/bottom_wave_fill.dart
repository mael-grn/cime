import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/widgets/deep_blue_relief.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';

/// Remplissage en fondu doux et légèrement irrégulier depuis le bas vers le haut
/// en bleu nuit avec relief continu (zéro saut visuel à la fin de l'animation).
final class BottomWaveFill extends StatefulWidget {
  const BottomWaveFill({
    super.key,
    required this.isActive,
    this.duration = const Duration(milliseconds: 420),
    this.curve = AppAnimations.appleCurve,
  });

  final bool isActive;
  final Duration duration;
  final Curve curve;

  @override
  State<BottomWaveFill> createState() => _BottomWaveFillState();
}

final class _BottomWaveFillState extends State<BottomWaveFill> {
  ui.ImageShader? _noiseShader;

  @override
  void initState() {
    super.initState();
    final cached = NoiseTextureCache.shader;
    if (cached != null) {
      _noiseShader = cached;
    } else {
      NoiseTextureCache.load().then((_) {
        if (mounted) {
          setState(() => _noiseShader = NoiseTextureCache.shader);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: widget.isActive ? 1.0 : 0.0),
      duration: widget.duration,
      curve: widget.curve,
      builder: (context, progress, _) {
        if (progress <= 0.001) return const SizedBox.shrink();
        return CustomPaint(
          painter: _BottomSoftFillPainter(
            progress: progress,
            noiseShader: _noiseShader,
            isDark: isDark,
            paletteVersion: AppColors.paletteVersion,
          ),
        );
      },
    );
  }
}

final class _BottomSoftFillPainter extends CustomPainter {
  const _BottomSoftFillPainter({
    required this.progress,
    required this.noiseShader,
    required this.isDark,
    required this.paletteVersion,
  });

  final double progress;
  final ui.ImageShader? noiseShader;
  final bool isDark;
  final int paletteVersion;

  Path _buildOrganicTopPath(
    Size size, {
    required double baseY,
    required double irregularity,
    required double phase,
  }) {
    const steps = 16;
    final path = Path();

    for (var i = 0; i <= steps; i++) {
      final frac = i / steps;
      final x = frac * size.width;
      // Front très doux et légèrement irrégulier (sans effet de vague marquée)
      final offset = (math.sin(frac * math.pi * 1.9 + phase) * 0.6 +
              math.sin(frac * math.pi * 3.3 - phase * 1.1) * 0.4) *
          irregularity;
      final y = (baseY + offset).clamp(-14.0, size.height + 14.0);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    path
      ..lineTo(size.width + 12, size.height + 14)
      ..lineTo(-12, size.height + 14)
      ..close();
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final transient = math.sin(progress * math.pi);

    // Niveau de remplissage du bas vers le haut (dépasse légèrement aux extrémités)
    final baseY = (size.height + 12.0) * (1.0 - progress) - 12.0 * progress;
    final irregularity = transient * (size.height * 0.14).clamp(3.0, 6.5);
    final phase = progress * math.pi * 1.8;
    final featherSigma = transient * 11.0;

    final fillPath = progress >= 0.996
        ? (Path()..addRect(rect))
        : _buildOrganicTopPath(
            size,
            baseY: baseY,
            irregularity: irregularity,
            phase: phase,
          );

    // 1. Remplissage progressif avec bord supérieur fondu et relief présent dès la 1ère frame
    final fillPaint = Paint()
      ..shader = DeepBlueRelief.gradientFor(isDark).createShader(rect);
    if (featherSigma > 0.35) {
      fillPaint.maskFilter = ui.MaskFilter.blur(
        ui.BlurStyle.normal,
        featherSigma,
      );
    }
    canvas.drawPath(fillPath, fillPaint);

    // 2. Léger grain bruité transitoire sur le fondu
    final shader = noiseShader;
    if (shader != null && transient > 0.02) {
      canvas.save();
      canvas.clipPath(fillPath);
      canvas.drawRect(
        rect,
        Paint()
          ..shader = shader
          ..color = Color.fromARGB((transient * 0.11 * 255).round(), 255, 255, 255)
          ..blendMode = BlendMode.srcOver,
      );
      canvas.restore();
    }

    // 3. Biseau lumineux intérieur progressif (zéro saut à la fin)
    final bevelAlpha = progress.clamp(0.0, 1.0);
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(0.6),
      Radius.circular(size.height * 0.5),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const <double>[0.0, 0.48, 1.0],
          colors: <Color>[
            AppColors.pureWhite.withAlpha((0x3C * bevelAlpha).round()),
            AppColors.pureWhite.withAlpha(0x00),
            Colors.black.withAlpha((0x2C * bevelAlpha).round()),
          ],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _BottomSoftFillPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.noiseShader != noiseShader ||
        oldDelegate.isDark != isDark ||
        oldDelegate.paletteVersion != paletteVersion;
  }
}
