import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';

/// Surface verre dépoli (Frosted Glass) avec flou léger (`sigma 12`),
/// reflet spéculaire et texture de bruit pixel par pixel répétée côté GPU.
final class FrostedGlassSurface extends StatefulWidget {
  const FrostedGlassSurface({
    super.key,
    required this.borderRadius,
    required this.child,
    this.padding,
    this.topAlpha = 0x76,
    this.bottomAlpha = 0x4E,
    this.blurSigma = 12.0,
    this.noiseOpacity = 0.045,
  });

  final BorderRadius borderRadius;
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final int topAlpha;
  final int bottomAlpha;
  final double blurSigma;
  final double noiseOpacity;

  @override
  State<FrostedGlassSurface> createState() => _FrostedGlassSurfaceState();
}

final class _FrostedGlassSurfaceState extends State<FrostedGlassSurface> {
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
      borderRadius: widget.borderRadius,
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(
          sigmaX: widget.blurSigma,
          sigmaY: widget.blurSigma,
        ),
        child: CustomPaint(
          painter: _NoiseOverlayPainter(
            image: _noiseImage,
            opacity: widget.noiseOpacity,
          ),
          child: Container(
            padding: widget.padding,
            decoration: BoxDecoration(
              borderRadius: widget.borderRadius,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[
                  Color.fromARGB(widget.topAlpha, 255, 255, 255),
                  Color.fromARGB(widget.bottomAlpha, 255, 255, 255),
                ],
              ),
              border: widget.topAlpha > 0
                  ? Border.all(
                      color: const Color(0x6BFFFFFF),
                      width: 0.85,
                    )
                  : null,
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// Génère une seule fois une tuile de bruit monochrome 64×64 partagée en GPU.
abstract final class NoiseTextureCache {
  static const int _size = 64;
  static ui.Image? cached;
  static Future<ui.Image>? _loading;

  static Future<ui.Image> load() {
    final existing = cached;
    if (existing != null) return Future<ui.Image>.value(existing);
    return _loading ??= _generate();
  }

  static Future<ui.Image> _generate() {
    final completer = Completer<ui.Image>();
    final rng = math.Random(1337);
    final pixels = Uint8List(_size * _size * 4);

    for (var i = 0; i < _size * _size; i++) {
      final offset = i * 4;
      final luma = rng.nextInt(256);
      pixels[offset] = luma;
      pixels[offset + 1] = luma;
      pixels[offset + 2] = luma;
      pixels[offset + 3] = 255;
    }

    ui.decodeImageFromPixels(
      pixels,
      _size,
      _size,
      ui.PixelFormat.rgba8888,
      (image) {
        cached = image;
        completer.complete(image);
      },
    );
    return completer.future;
  }
}

final class _NoiseOverlayPainter extends CustomPainter {
  const _NoiseOverlayPainter({
    required this.image,
    required this.opacity,
  });

  final ui.Image? image;
  final double opacity;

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

    final paint = Paint()
      ..shader = shader
      ..color = Color.fromARGB((opacity * 255).round(), 255, 255, 255)
      ..blendMode = BlendMode.srcOver;

    canvas.drawRect(Offset.zero & size, paint);
  }

  @override
  bool shouldRepaint(covariant _NoiseOverlayPainter oldDelegate) {
    return oldDelegate.image != image || oldDelegate.opacity != opacity;
  }
}
