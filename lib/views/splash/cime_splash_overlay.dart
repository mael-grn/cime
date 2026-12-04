import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';

/// Animation d'ouverture Cîme (sans titre, sans sur-zoom, résolution native nette) :
/// - Paysage affiché en `BoxFit.contain` centré sur fond blanc pur
/// - Parallaxe douce sur 3 plans de profondeur + bruit subtil sur les contours
/// - Transition finale floutée + bruitée vers la carte préchargée dessous
final class CimeSplashOverlay extends StatefulWidget {
  const CimeSplashOverlay({
    super.key,
    required this.onFinished,
  });

  final VoidCallback onFinished;

  @override
  State<CimeSplashOverlay> createState() => _CimeSplashOverlayState();
}

final class _CimeSplashOverlayState extends State<CimeSplashOverlay>
    with SingleTickerProviderStateMixin {
  static const List<String> _assets = <String>[
    'assets/images/splash_full.png',
    'assets/images/splash_far.png',
    'assets/images/splash_mid.png',
    'assets/images/splash_near.png',
  ];

  late final AnimationController _controller;
  ui.Image? _noiseImage;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        widget.onFinished();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _precacheAndStart();
    }
  }

  Future<void> _precacheAndStart() async {
    final noiseFuture = NoiseTextureCache.load();
    await Future.wait<void>(<Future<void>>[
      for (final path in _assets) precacheImage(AssetImage(path), context),
    ]);
    final noise = await noiseFuture;
    if (!mounted) return;
    setState(() => _noiseImage = noise);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _controller.forward();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;

        final enterT = Curves.easeOutCubic.transform((t / 0.24).clamp(0.0, 1.0));
        final zoomT = const Cubic(0.22, 0.0, 0.25, 1.0)
            .transform((t / 0.86).clamp(0.0, 1.0));
        final exitT = const Cubic(0.4, 0.0, 0.2, 1.0)
            .transform(((t - 0.62) / 0.38).clamp(0.0, 1.0));

        final overlayOpacity = (1.0 - exitT).clamp(0.0, 1.0);
        final exitBlur = exitT * 16.0;
        final exitNoiseBell = math.sin(exitT * math.pi);

        return IgnorePointer(
          child: Opacity(
            opacity: overlayOpacity,
            child: ColoredBox(
              color: AppColors.pureWhite,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  // Paysage centré à résolution native (BoxFit.contain : net, zéro pixelisation)
                  Center(
                    child: AspectRatio(
                      aspectRatio: 1024 / 571,
                      child: Stack(
                        fit: StackFit.expand,
                        children: <Widget>[
                          _ParallaxPlane(
                            assetPath: 'assets/images/splash_full.png',
                            scale: 0.98 + zoomT * 0.06,
                            offset: Offset.zero,
                            opacity: enterT * 0.85,
                          ),
                          _ParallaxPlane(
                            assetPath: 'assets/images/splash_far.png',
                            scale: 0.98 + zoomT * 0.09,
                            offset: Offset(-zoomT * 4, -zoomT * 6),
                            opacity: enterT,
                          ),
                          _ParallaxPlane(
                            assetPath: 'assets/images/splash_mid.png',
                            scale: 1.00 + zoomT * 0.17,
                            offset: Offset(zoomT * 8, zoomT * 5),
                            opacity: enterT,
                          ),
                          _ParallaxPlane(
                            assetPath: 'assets/images/splash_near.png',
                            scale: 1.01 + zoomT * 0.28,
                            offset: Offset(zoomT * 16, zoomT * 18),
                            opacity: enterT,
                          ),
                          // Bruit givré concentré sur les contours du paysage
                          Positioned.fill(
                            child: CustomPaint(
                              painter: _EdgeContourNoisePainter(
                                image: _noiseImage,
                                opacity: enterT * 0.12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Transition finale floutée + bruitée vers la carte
                  if (exitBlur > 0.2)
                    BackdropFilter(
                      filter: ui.ImageFilter.blur(
                        sigmaX: exitBlur,
                        sigmaY: exitBlur,
                      ),
                      child: CustomPaint(
                        painter: _FullNoisePainter(
                          image: _noiseImage,
                          opacity: exitNoiseBell * 0.14,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

final class _ParallaxPlane extends StatelessWidget {
  const _ParallaxPlane({
    required this.assetPath,
    required this.scale,
    required this.offset,
    required this.opacity,
  });

  final String assetPath;
  final double scale;
  final Offset offset;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: opacity.clamp(0.0, 1.0),
      child: Transform.translate(
        offset: offset,
        child: Transform.scale(
          scale: scale,
          child: Image.asset(
            assetPath,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
          ),
        ),
      ),
    );
  }
}

/// Applique un grain bruité doux sur les contours/bords du paysage pour fondre
/// organiquement les crêtes dans le fond blanc.
final class _EdgeContourNoisePainter extends CustomPainter {
  const _EdgeContourNoisePainter({
    required this.image,
    required this.opacity,
  });

  final ui.Image? image;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    final img = image;
    if (img == null || opacity <= 0.005 || size.isEmpty) return;

    final rect = Offset.zero & size;
    canvas.saveLayer(rect, Paint());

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
      rect,
      Paint()
        ..shader = shader
        ..color = Color.fromARGB((opacity * 255).round(), 255, 255, 255),
    );

    // Masque radial : transparent au centre, opaque sur les contours
    final maskShader = ui.Gradient.radial(
      rect.center,
      size.width * 0.56,
      const <Color>[
        Color(0x00FFFFFF),
        Color(0x44FFFFFF),
        Color(0xFFFFFFFF),
      ],
      const <double>[0.45, 0.78, 1.0],
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = maskShader
        ..blendMode = BlendMode.dstIn,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _EdgeContourNoisePainter oldDelegate) {
    return oldDelegate.image != image || oldDelegate.opacity != opacity;
  }
}

final class _FullNoisePainter extends CustomPainter {
  const _FullNoisePainter({
    required this.image,
    required this.opacity,
  });

  final ui.Image? image;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    final img = image;
    if (img == null || opacity <= 0.005 || size.isEmpty) return;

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
        ..color = Color.fromARGB((opacity * 255).round(), 255, 255, 255),
    );
  }

  @override
  bool shouldRepaint(covariant _FullNoisePainter oldDelegate) {
    return oldDelegate.image != image || oldDelegate.opacity != opacity;
  }
}
