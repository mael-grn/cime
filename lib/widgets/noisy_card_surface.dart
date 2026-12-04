import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';

/// Surface de carte opaque bleu clair / gris avec grain bruité léger,
/// sans flou (`BackdropFilter`) ni transparence.
final class NoisyCardSurface extends StatefulWidget {
  const NoisyCardSurface({
    super.key,
    required this.borderRadius,
    required this.child,
    this.padding,
  });

  final BorderRadius borderRadius;
  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  State<NoisyCardSurface> createState() => _NoisyCardSurfaceState();
}

final class _NoisyCardSurfaceState extends State<NoisyCardSurface> {
  ui.Image? _noiseImage;

  @override
  void initState() {
    super.initState();
    final cached = NoiseTextureCache.cached;
    if (cached != null) {
      _noiseImage = cached;
    } else {
      NoiseTextureCache.load().then((img) {
        if (mounted) setState(() => _noiseImage = img);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: widget.borderRadius,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: widget.borderRadius,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              Color(0xFFEAF0F7),
              Color(0xFFE0E8F2),
            ],
          ),
        ),
        child: CustomPaint(
          painter: _CardNoisePainter(image: _noiseImage),
          child: Padding(
            padding: widget.padding ?? EdgeInsets.zero,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

final class _CardNoisePainter extends CustomPainter {
  const _CardNoisePainter({required this.image});

  final ui.Image? image;

  @override
  void paint(Canvas canvas, Size size) {
    final img = image;
    if (img == null || size.isEmpty) return;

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
        ..color = const Color(0x0B0C1E3E),
    );
  }

  @override
  bool shouldRepaint(covariant _CardNoisePainter oldDelegate) {
    return oldDelegate.image != image;
  }
}
