import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/controllers/navigation_controller.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';

/// Bandeau visuel de bas de page (sous la barre de navigation, sans superposition).
/// Anime une transition décalée (parallaxe) avec flou + bruit givré lors de l'arrivée.
final class PageBottomArtwork extends StatefulWidget {
  const PageBottomArtwork({
    super.key,
    required this.tab,
    required this.assetPath,
    this.height = 190,
  });

  final AppTab tab;
  final String assetPath;
  final double height;

  @override
  State<PageBottomArtwork> createState() => _PageBottomArtworkState();
}

final class _PageBottomArtworkState extends State<PageBottomArtwork>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  ui.Image? _noiseImage;
  NavigationController? _nav;
  bool _wasActive = false;
  int _enterDirection = 1;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
      value: 1.0,
    );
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
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nav = AppScope.of(context).navigationController;
    if (_nav != nav) {
      _nav?.removeListener(_onNavChanged);
      _nav = nav;
      _wasActive = nav.currentTab == widget.tab;
      nav.addListener(_onNavChanged);
    }
  }

  void _onNavChanged() {
    final nav = _nav;
    if (nav == null || !mounted) return;
    final isNowActive = nav.currentTab == widget.tab;
    if (isNowActive && !_wasActive) {
      _enterDirection = nav.direction;
      _controller.forward(from: 0.0);
    }
    _wasActive = isNowActive;
  }

  @override
  void dispose() {
    _nav?.removeListener(_onNavChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: widget.height,
      child: ClipRect(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            // Décalage volontaire par rapport au glissé de la page (parallaxe)
            final delayedT = const Interval(
              0.10,
              1.0,
              curve: Cubic(0.22, 1.0, 0.36, 1.0),
            ).transform(_controller.value);

            final dx = (1.0 - delayedT) * 56.0 * _enterDirection;
            final dy = (1.0 - delayedT) * 14.0;
            final bell = math.sin(delayedT * math.pi);
            final blurSigma = bell * 9.0;

            Widget artwork = Image.asset(
              widget.assetPath,
              fit: BoxFit.cover,
              alignment: Alignment.bottomCenter,
              width: double.infinity,
              height: double.infinity,
              filterQuality: FilterQuality.high,
            );

            // Fondu doux en haut pour marier l'image avec le fond #F6F9FD
            artwork = ShaderMask(
              shaderCallback: (rect) {
                return const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    Color(0x00FFFFFF),
                    Color(0xFFFFFFFF),
                  ],
                  stops: <double>[0.0, 0.20],
                ).createShader(rect);
              },
              blendMode: BlendMode.dstIn,
              child: artwork,
            );

            if (blurSigma > 0.25) {
              artwork = ImageFiltered(
                imageFilter: ui.ImageFilter.blur(
                  sigmaX: blurSigma,
                  sigmaY: blurSigma,
                ),
                child: artwork,
              );
            }

            return Transform.translate(
              offset: Offset(dx, dy),
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  artwork,
                  if (bell > 0.03)
                    CustomPaint(
                      painter: _ArtworkNoisePainter(
                        image: _noiseImage,
                        opacity: bell * 0.14,
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

final class _ArtworkNoisePainter extends CustomPainter {
  const _ArtworkNoisePainter({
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
  bool shouldRepaint(covariant _ArtworkNoisePainter oldDelegate) {
    return oldDelegate.image != image || oldDelegate.opacity != opacity;
  }
}
