import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';

/// Animation d'ouverture cinématique Cîme :
/// - Précharge d'abord les 4 plans PNG en mémoire GPU avant de démarrer l'horloge
///   (garantit 100 % des 2.4 s visibles, zéro frame sautée au cold-start)
/// - Parallaxe 3 plans + zoom en profondeur + transition finale flou/bruit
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
      duration: const Duration(milliseconds: 2400),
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

    // Démarre l'animation uniquement une fois tous les plans décodés en GPU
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

        final enterT = Curves.easeOutCubic.transform((t / 0.26).clamp(0.0, 1.0));
        final zoomT = const Cubic(0.22, 0.0, 0.25, 1.0)
            .transform((t / 0.88).clamp(0.0, 1.0));
        final exitT = const Cubic(0.4, 0.0, 0.2, 1.0)
            .transform(((t - 0.64) / 0.36).clamp(0.0, 1.0));

        final overlayOpacity = (1.0 - exitT).clamp(0.0, 1.0);
        final exitBlur = exitT * 18.0;
        final noiseBell = math.sin(exitT * math.pi);
        final nearDofBlur = (zoomT * 4.5).clamp(0.0, 4.5);

        return IgnorePointer(
          child: Opacity(
            opacity: overlayOpacity,
            child: ColoredBox(
              color: AppColors.pureWhite,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  _ParallaxPlane(
                    assetPath: 'assets/images/splash_full.png',
                    scale: 1.0 + zoomT * 0.12,
                    offset: Offset(0, -zoomT * 6),
                    opacity: enterT * 0.85,
                  ),
                  _ParallaxPlane(
                    assetPath: 'assets/images/splash_far.png',
                    scale: 1.0 + zoomT * 0.16,
                    offset: Offset(-zoomT * 6, -zoomT * 12),
                    opacity: enterT,
                  ),
                  _ParallaxPlane(
                    assetPath: 'assets/images/splash_mid.png',
                    scale: 1.02 + zoomT * 0.36,
                    offset: Offset(zoomT * 14, zoomT * 10),
                    opacity: enterT,
                  ),
                  _ParallaxPlane(
                    assetPath: 'assets/images/splash_near.png',
                    scale: 1.05 + zoomT * 0.72,
                    offset: Offset(zoomT * 28, zoomT * 46),
                    opacity: enterT,
                    blurSigma: nearDofBlur,
                  ),
                  Positioned(
                    top: MediaQuery.sizeOf(context).height * 0.16,
                    left: 0,
                    right: 0,
                    child: Transform.translate(
                      offset: Offset(0, (1.0 - enterT) * 14 - exitT * 18),
                      child: Opacity(
                        opacity: (enterT * (1.0 - exitT * 1.2)).clamp(0.0, 1.0),
                        child: const Text(
                          'Cîme',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 38,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.8,
                            color: AppColors.deepMidnightBlue,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (exitBlur > 0.2)
                    BackdropFilter(
                      filter: ui.ImageFilter.blur(
                        sigmaX: exitBlur,
                        sigmaY: exitBlur,
                      ),
                      child: CustomPaint(
                        painter: _SplashNoisePainter(
                          image: _noiseImage,
                          opacity: noiseBell * 0.16,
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
    this.blurSigma = 0.0,
  });

  final String assetPath;
  final double scale;
  final Offset offset;
  final double opacity;
  final double blurSigma;

  @override
  Widget build(BuildContext context) {
    Widget child = Image.asset(
      assetPath,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      filterQuality: FilterQuality.medium,
    );

    if (blurSigma > 0.3) {
      child = ImageFiltered(
        imageFilter: ui.ImageFilter.blur(
          sigmaX: blurSigma,
          sigmaY: blurSigma,
        ),
        child: child,
      );
    }

    return Opacity(
      opacity: opacity.clamp(0.0, 1.0),
      child: Transform.translate(
        offset: offset,
        child: Transform.scale(
          scale: scale,
          child: child,
        ),
      ),
    );
  }
}

final class _SplashNoisePainter extends CustomPainter {
  const _SplashNoisePainter({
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
  bool shouldRepaint(covariant _SplashNoisePainter oldDelegate) {
    return oldDelegate.image != image || oldDelegate.opacity != opacity;
  }
}
