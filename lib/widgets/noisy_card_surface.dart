import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';

/// Surface de tuile en verre dépoli moderne (style barre de navigation) :
/// - Flou léger (`sigma 10`) + grain bruité fin GPU
/// - Dégradé glacé translucide, reflet diagonal spéculaire et liseré biseauté
/// - Relief ambiant doux et moderne.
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
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: widget.borderRadius,
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x160C1E3E),
            blurRadius: 18,
            offset: Offset(0, 7),
            spreadRadius: -4,
          ),
          BoxShadow(
            color: Color(0x0D0C1E3E),
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: widget.borderRadius,
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: widget.borderRadius,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                stops: <double>[0.0, 0.48, 1.0],
                colors: <Color>[
                  Color(0xE8F6FAFF),
                  Color(0xD9E6EFF9),
                  Color(0xE0DAE6F4),
                ],
              ),
            ),
            child: CustomPaint(
              painter: _CardNoisePainter(image: _noiseImage),
              foregroundPainter: _GlassReliefRimPainter(
                borderRadius: widget.borderRadius,
              ),
              child: Padding(
                padding: widget.padding ?? EdgeInsets.zero,
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

final class _CardNoisePainter extends CustomPainter {
  const _CardNoisePainter({required this.image});

  final ui.Image? image;

  static final Float64List _matrix = Float64List.fromList(const <double>[
    0.5, 0, 0, 0,
    0, 0.5, 0, 0,
    0, 0, 1, 0,
    0, 0, 0, 1,
  ]);

  @override
  void paint(Canvas canvas, Size size) {
    final img = image;
    if (img == null || size.isEmpty) return;

    final shader = ui.ImageShader(
      img,
      ui.TileMode.repeated,
      ui.TileMode.repeated,
      _matrix,
    );
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = shader
        ..color = const Color(0x0F0C1E3E),
    );
  }

  @override
  bool shouldRepaint(covariant _CardNoisePainter oldDelegate) {
    return oldDelegate.image != image;
  }
}

/// Peint le reflet spéculaire diagonal et le biseau lumineux 1px (clair en haut,
/// légèrement ombré en bas) pour un relief verre dépoli moderne.
final class _GlassReliefRimPainter extends CustomPainter {
  const _GlassReliefRimPainter({required this.borderRadius});

  final BorderRadius borderRadius;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final rect = Offset.zero & size;
    final rrect = borderRadius.toRRect(rect);

    // 1. Reflet spéculaire supérieur doux
    final sheenPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomCenter,
        stops: <double>[0.0, 0.42, 0.72],
        colors: <Color>[
          Color(0x70FFFFFF),
          Color(0x1CFFFFFF),
          Color(0x00FFFFFF),
        ],
      ).createShader(rect);
    canvas.drawRRect(rrect, sheenPaint);

    // 2. Liseré biseauté 1px : éclat blanc en haut -> ombre froide subtile en bas
    final rimRect = rrect.deflate(0.55);
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: <double>[0.0, 0.52, 1.0],
        colors: <Color>[
          Color(0xD8FFFFFF),
          Color(0x4AFFFFFF),
          Color(0x280C1E3E),
        ],
      ).createShader(rect);
    canvas.drawRRect(rimRect, rimPaint);
  }

  @override
  bool shouldRepaint(covariant _GlassReliefRimPainter oldDelegate) {
    return oldDelegate.borderRadius != borderRadius;
  }
}
