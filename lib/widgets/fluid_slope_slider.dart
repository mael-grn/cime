import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';

/// Slider d'opacité fluide verrouillé exactement sous le doigt :
/// - Remplissage organique `Deep Midnight Blue` jusqu'au centre du bouton sous le doigt
/// - Halo flouté + bruit GPU `Electric Cobalt` actif pendant le mouvement
final class FluidSlopeSlider extends StatefulWidget {
  const FluidSlopeSlider({
    super.key,
    required this.value,
    required this.motionIntensity,
    required this.phase,
  });

  /// Position normalisée [0.0 .. 1.0] du centre du bouton dans la piste.
  final double value;

  /// Intensité de mouvement [0.0 .. 1.0] pilotant l'ondulation et le bruit.
  final double motionIntensity;

  /// Phase continue de l'onde fluide.
  final double phase;

  @override
  State<FluidSlopeSlider> createState() => _FluidSlopeSliderState();
}

final class _FluidSlopeSliderState extends State<FluidSlopeSlider> {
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
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppDimensions.pillRadius),
      child: CustomPaint(
        painter: _FluidSliderPainter(
          value: widget.value,
          motion: widget.motionIntensity,
          phase: widget.phase,
          noiseImage: _noiseImage,
        ),
      ),
    );
  }
}

final class _FluidSliderPainter extends CustomPainter {
  const _FluidSliderPainter({
    required this.value,
    required this.motion,
    required this.phase,
    required this.noiseImage,
  });

  final double value;
  final double motion;
  final double phase;
  final ui.Image? noiseImage;

  Path _buildWavePath(
    Size size, {
    required double headX,
    required double amplitude,
    required double wavePhase,
  }) {
    final path = Path()..moveTo(-12, 0);
    const steps = 14;
    for (var i = 0; i <= steps; i++) {
      final frac = i / steps;
      final y = frac * size.height;
      final wave = math.sin(frac * math.pi * 2.2 + wavePhase) * 0.65 +
          math.sin(frac * math.pi * 3.6 - wavePhase * 1.3) * 0.35;
      final x = (headX + wave * amplitude).clamp(0.0, size.width + 16.0);
      path.lineTo(x, y);
    }
    path
      ..lineTo(-12, size.height)
      ..close();
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final thumbDiameter = size.height;
    final radius = thumbDiameter / 2;
    final travel = (size.width - thumbDiameter).clamp(0.0, size.width);
    final thumbCenterX = radius + (value.clamp(0.0, 1.0) * travel);

    final amp = motion * 9.0;

    // 1. Halo flouté + bruité autour du front fluide pendant le glissement
    if (motion > 0.02) {
      final mistPath = _buildWavePath(
        size,
        headX: thumbCenterX + radius * 0.75,
        amplitude: amp * 1.35,
        wavePhase: phase + 0.9,
      );
      canvas.drawPath(
        mistPath,
        Paint()
          ..color = Color.fromARGB((motion * 130).round(), 29, 78, 158)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );

      final img = noiseImage;
      if (img != null) {
        canvas.save();
        canvas.clipPath(mistPath);
        final shader = ui.ImageShader(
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
            ..shader = shader
            ..color = Color.fromARGB((motion * 68).round(), 255, 255, 255),
        );
        canvas.restore();
      }
    }

    // 2. Corps fluide bleu nuit jusqu'au centre du bouton sous le doigt
    final bodyPath = _buildWavePath(
      size,
      headX: thumbCenterX,
      amplitude: amp,
      wavePhase: phase,
    );
    canvas.drawPath(
      bodyPath,
      Paint()
        ..color = AppColors.deepMidnightBlue
        ..maskFilter = motion > 0.02
            ? MaskFilter.blur(BlurStyle.normal, motion * 3.0)
            : null,
    );

    // 3. Bouton du slider exactement centré sous le doigt (rond plein bleu nuit)
    canvas.drawCircle(
      Offset(thumbCenterX, radius),
      radius,
      Paint()..color = AppColors.deepMidnightBlue,
    );
  }

  @override
  bool shouldRepaint(covariant _FluidSliderPainter oldDelegate) {
    return oldDelegate.value != value ||
        oldDelegate.motion != motion ||
        oldDelegate.phase != phase ||
        oldDelegate.noiseImage != noiseImage;
  }
}
