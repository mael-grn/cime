import 'dart:math' as math;
import 'dart:ui';
import 'package:material_ui/material_ui.dart';

/// Surface verre dépoli (Frosted Glass) réutilisable :
/// - Flou modéré (`sigma 12`) pour garder la transparence du fond
/// - Dégradé translucide léger + liseré spéculaire subtil + micro-grain givré
final class FrostedGlassSurface extends StatelessWidget {
  const FrostedGlassSurface({
    super.key,
    required this.borderRadius,
    required this.child,
    this.padding,
    this.topAlpha = 0x78,
    this.bottomAlpha = 0x52,
    this.blurSigma = 12.0,
  });

  final BorderRadius borderRadius;
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final int topAlpha;
  final int bottomAlpha;
  final double blurSigma;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: borderRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: CustomPaint(
          painter: const _FrostGrainPainter(),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              borderRadius: borderRadius,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[
                  Color.fromARGB(topAlpha, 255, 255, 255),
                  Color.fromARGB(bottomAlpha, 255, 255, 255),
                ],
              ),
              border: Border.all(
                color: const Color(0x6BFFFFFF),
                width: 0.85,
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Texture de micro-grain givré déterministe (très légère, ~3.5 % d'opacité).
final class _FrostGrainPainter extends CustomPainter {
  const _FrostGrainPainter();

  static final List<Offset> _points = _generateNormalizedPoints();

  static List<Offset> _generateNormalizedPoints() {
    final rng = math.Random(42);
    return List<Offset>.generate(
      140,
      (_) => Offset(rng.nextDouble(), rng.nextDouble()),
      growable: false,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final lightPaint = Paint()..color = const Color(0x0AFFFFFF);
    final darkPaint = Paint()..color = const Color(0x070A0D14);

    for (var i = 0; i < _points.length; i++) {
      final p = _points[i];
      canvas.drawRect(
        Rect.fromLTWH(p.dx * size.width, p.dy * size.height, 1.2, 1.2),
        i.isEven ? lightPaint : darkPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FrostGrainPainter oldDelegate) => false;
}
