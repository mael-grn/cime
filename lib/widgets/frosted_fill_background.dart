import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';

/// Arrière-plan animé bleu nuit (`Deep Midnight Blue`) avec progression
/// floutée + bruitée depuis la gauche vers la droite.
final class FrostedFillBackground extends StatefulWidget {
  const FrostedFillBackground({
    super.key,
    required this.isActive,
    this.duration = const Duration(milliseconds: 360),
    this.curve = const Cubic(0.22, 1.0, 0.36, 1.0),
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
          painter: _NoisyBlurFillPainter(
            progress: progress,
            noiseImage: _noiseImage,
          ),
        );
      },
    );
  }
}

final class _NoisyBlurFillPainter extends CustomPainter {
  const _NoisyBlurFillPainter({
    required this.progress,
    required this.noiseImage,
  });

  final double progress;
  final ui.Image? noiseImage;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    // Étend légèrement au-delà de 1.0 pour que le bord flouté sorte complètement à t = 1.0
    const feather = 0.28;
    final head = progress * (1.0 + feather);
    final tail = (head - feather).clamp(0.0, 1.0);
    final mid = ((tail + head) * 0.5).clamp(0.0, 1.0);
    final clampedHead = head.clamp(0.0, 1.0);

    final rect = Offset.zero & size;

    // 1. Halo diffus sur le front de progression (effet flou dans le verre)
    if (progress < 0.995) {
      final glowWidth = (size.width * clampedHead).clamp(0.0, size.width);
      final glowPaint = Paint()
        ..color = const Color(0x661D4E9E)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
      canvas.drawRect(
        Rect.fromLTWH(0, 0, glowWidth, size.height),
        glowPaint,
      );
    }

    // 2. Corps bleu foncé avec dégradé flouté sur le bord avant
    final fillShader = ui.Gradient.linear(
      Offset.zero,
      Offset(size.width, 0),
      <Color>[
        AppColors.deepMidnightBlue,
        AppColors.deepMidnightBlue,
        const Color(0xD91D4E9E),
        const Color(0x001D4E9E),
      ],
      <double>[0.0, tail, mid, clampedHead],
    );
    canvas.drawRect(rect, Paint()..shader = fillShader);

    // 3. Grain bruité intégré à la zone remplie
    final img = noiseImage;
    if (img != null) {
      final noiseWidth = (size.width * clampedHead).clamp(0.0, size.width);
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
      final noisePaint = Paint()
        ..shader = noiseShader
        ..color = Color.fromARGB((progress * 26).round(), 255, 255, 255)
        ..blendMode = BlendMode.srcOver;
      canvas.drawRect(
        Rect.fromLTWH(0, 0, noiseWidth, size.height),
        noisePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _NoisyBlurFillPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.noiseImage != noiseImage;
  }
}
