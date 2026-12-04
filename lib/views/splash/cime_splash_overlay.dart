import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';

/// Animation d'ouverture cinématique Cîme :
/// - Découpage 3 plans parallaxe (sommets lointains, crête centrale, premier plan sapins)
/// - Zoom en profondeur avec flou de profondeur de champ sur le premier plan
/// - Transition finale floutée + bruitée révélant la carte déjà chargée dessous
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
  late final AnimationController _controller;
  ui.Image? _noiseImage;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2250),
    );

    final cached = NoiseTextureCache.cached;
    if (cached != null) {
      _noiseImage = cached;
    } else {
      NoiseTextureCache.load().then((img) {
        if (mounted) setState(() => _noiseImage = img);
      });
    }

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        widget.onFinished();
      }
    });
    _controller.forward();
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

        // Apparition douce (0.0 -> 0.28)
        final enterT = Curves.easeOutCubic.transform((t / 0.28).clamp(0.0, 1.0));
        // Zoom parallaxe continu (0.0 -> 0.88)
        final zoomT = const Cubic(0.22, 0.0, 0.28, 1.0)
            .transform((t / 0.88).clamp(0.0, 1.0));
        // Transition flou + bruit + sortie (0.62 -> 1.0)
        final exitT = const Cubic(0.4, 0.0, 0.2, 1.0)
            .transform(((t - 0.62) / 0.38).clamp(0.0, 1.0));

        final overlayOpacity = (1.0 - exitT).clamp(0.0, 1.0);
        final exitBlur = exitT * 18.0;
        final noiseBell = math.sin(exitT * math.pi);

        // Profondeur de champ : le premier plan se floute légèrement en se rapprochant
        final nearDofBlur = (zoomT * 4.5).clamp(0.0, 4.5);

        return IgnorePointer(
          child: Opacity(
            opacity: overlayOpacity,
            child: ColoredBox(
              color: AppColors.pureWhite,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  // Plan 0 : base douce pour éviter toute couture
                  _ParallaxPlane(
                    assetPath: 'assets/images/splash_full.png',
                    scale: 1.0 + zoomT * 0.12,
                    offset: Offset(0, -zoomT * 6),
                    opacity: enterT * 0.85,
                  ),
                  // Plan 1 : sommets lointains (lent)
                  _ParallaxPlane(
                    assetPath: 'assets/images/splash_far.png',
                    scale: 1.0 + zoomT * 0.16,
                    offset: Offset(-zoomT * 6, -zoomT * 12),
                    opacity: enterT,
                  ),
                  // Plan 2 : crête centrale enneigée (vitesse moyenne)
                  _ParallaxPlane(
                    assetPath: 'assets/images/splash_mid.png',
                    scale: 1.02 + zoomT * 0.36,
                    offset: Offset(zoomT * 14, zoomT * 10),
                    opacity: enterT,
                  ),
                  // Plan 3 : premier plan sapins + ombre (zoom rapide + profondeur de champ)
                  _ParallaxPlane(
                    assetPath: 'assets/images/splash_near.png',
                    scale: 1.05 + zoomT * 0.72,
                    offset: Offset(zoomT * 28, zoomT * 46),
                    opacity: enterT,
                    blurSigma: nearDofBlur,
                  ),
                  // Titre minimaliste Cîme dans le ciel blanc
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
                  // Transition finale flou + bruit givré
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
