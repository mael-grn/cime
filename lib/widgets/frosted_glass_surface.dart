import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';

/// Surface opaque légèrement bruitée sans flou GPU :
/// - Fond blanc glacier opaque (dégradé `#FFFFFF` -> `#F4F7FB`)
/// - Réutilise un unique `ImageShader` bruité pré-alloué côté GPU (`NoiseTextureCache.shader`).
final class FrostedGlassSurface extends StatefulWidget {
  const FrostedGlassSurface({
    super.key,
    required this.borderRadius,
    required this.child,
    this.padding,
    this.topAlpha = 0xFF,
    this.bottomAlpha = 0xFF,
    this.noiseOpacity = 0.032,
    this.blurEnabled = false,
    this.blueSheen = false,
    this.softSheen = false,
    this.subtle = false,
    this.showBorder = true,
  });

  final BorderRadius borderRadius;
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final int topAlpha;
  final int bottomAlpha;
  final double noiseOpacity;
  final bool blurEnabled;
  final bool blueSheen;
  final bool softSheen;
  final bool subtle;
  final bool showBorder;

  @override
  State<FrostedGlassSurface> createState() => _FrostedGlassSurfaceState();
}

final class _FrostedGlassSurfaceState extends State<FrostedGlassSurface> {
  ui.ImageShader? _noiseShader;

  @override
  void initState() {
    super.initState();
    final cached = NoiseTextureCache.shader;
    if (cached != null) {
      _noiseShader = cached;
    } else {
      NoiseTextureCache.load().then((_) {
        if (mounted) {
          setState(() => _noiseShader = NoiseTextureCache.shader);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gradientColors = isDark
        ? (widget.softSheen
            ? <Color>[
                AppColors.darkSurface.withAlpha(widget.topAlpha),
                AppColors.darkSurfaceBottom.withAlpha(widget.bottomAlpha),
              ]
            : <Color>[
                AppColors.darkSurfaceTop.withAlpha(widget.topAlpha),
                AppColors.darkSurfaceBottom.withAlpha(widget.bottomAlpha),
              ])
        : (widget.softSheen
            ? <Color>[
                AppColors.surfaceElevatedLightTop.withAlpha(widget.topAlpha),
                AppColors.inputIdleLightBottom.withAlpha(widget.bottomAlpha),
              ]
            : <Color>[
                AppColors.pureWhite.withAlpha(widget.topAlpha),
                AppColors.surfaceSoftBottom.withAlpha(widget.bottomAlpha),
              ]);

    final Widget clipped = ClipRRect(
      borderRadius: widget.borderRadius,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: widget.borderRadius,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: gradientColors,
          ),
          border: widget.showBorder && !widget.blueSheen && widget.topAlpha > 0
              ? Border.all(
                  color: isDark
                      ? AppColors.pureWhite.withAlpha(0x24)
                      : AppColors.surfaceBorderLight,
                  width: 0.9,
                )
              : null,
        ),
        child: CustomPaint(
          painter: _NoiseOverlayPainter(
            shader: _noiseShader,
            opacity: widget.noiseOpacity,
            blueSheen: widget.blueSheen,
            softSheen: widget.softSheen,
            subtle: widget.subtle,
            isDark: isDark,
            paletteVersion: AppColors.paletteVersion,
            borderRadius: widget.borderRadius,
          ),
          child: Padding(
            padding: widget.padding ?? EdgeInsets.zero,
            child: widget.child,
          ),
        ),
      ),
    );

    if (!widget.blueSheen) return clipped;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: widget.borderRadius,
        boxShadow: widget.subtle
            ? (isDark
                ? <BoxShadow>[
                    BoxShadow(
                      color: Colors.black.withAlpha(0x32),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                      spreadRadius: -2,
                    ),
                  ]
                : <BoxShadow>[
                    BoxShadow(
                      color: AppColors.deepMidnightBlue.withAlpha(0x0E),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                      spreadRadius: -2,
                    ),
                  ])
            : (isDark
                ? <BoxShadow>[
                    BoxShadow(
                      color: Colors.black.withAlpha(0x52),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                      spreadRadius: -3,
                    ),
                    BoxShadow(
                      color: Colors.black.withAlpha(0x2E),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : <BoxShadow>[
                    BoxShadow(
                      color: AppColors.deepMidnightBlue.withAlpha(0x16),
                      blurRadius: 14,
                      offset: const Offset(0, 5),
                      spreadRadius: -3,
                    ),
                    BoxShadow(
                      color: AppColors.deepMidnightBlue.withAlpha(0x0D),
                      blurRadius: 3,
                      offset: const Offset(0, 1.5),
                    ),
                  ]),
      ),
      child: clipped,
    );
  }
}

/// Génère une seule fois une tuile de bruit monochrome 64×64 et son `ImageShader`
/// partagés sur tout l'arbre de widgets (zéro allocation GPU/GC par frame).
abstract final class NoiseTextureCache {
  static const int _size = 64;
  static ui.Image? cached;
  static ui.ImageShader? shader;
  static Future<ui.Image>? _loading;

  static final Float64List _shaderMatrix = Float64List.fromList(const <double>[
    0.5, 0, 0, 0,
    0, 0.5, 0, 0,
    0, 0, 1, 0,
    0, 0, 0, 1,
  ]);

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
        shader = ui.ImageShader(
          image,
          ui.TileMode.repeated,
          ui.TileMode.repeated,
          _shaderMatrix,
        );
        completer.complete(image);
      },
    );
    return completer.future;
  }
}

final class _NoiseOverlayPainter extends CustomPainter {
  const _NoiseOverlayPainter({
    required this.shader,
    required this.opacity,
    required this.blueSheen,
    required this.softSheen,
    required this.subtle,
    required this.isDark,
    required this.paletteVersion,
    required this.borderRadius,
  });

  final ui.ImageShader? shader;
  final double opacity;
  final bool blueSheen;
  final bool softSheen;
  final bool subtle;
  final bool isDark;
  final int paletteVersion;
  final BorderRadius borderRadius;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;

    if (blueSheen) {
      // 1. Reflet bleu glacier officiel venant du bas
      final sheenPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          stops: softSheen
              ? const <double>[0.0, 0.5, 1.0]
              : const <double>[0.0, 0.42, 0.85, 1.0],
          colors: isDark
              ? (subtle
                  ? <Color>[
                      AppColors.darkAccentBlue.withAlpha(0x1C),
                      AppColors.darkAccentHighlight.withAlpha(0x0A),
                      AppColors.darkAccentHighlight.withAlpha(0x00),
                    ]
                  : softSheen
                      ? <Color>[
                          AppColors.darkAccentBlue.withAlpha(0x40),
                          AppColors.darkAccentHighlight.withAlpha(0x18),
                          AppColors.darkAccentHighlight.withAlpha(0x05),
                        ]
                      : <Color>[
                          AppColors.darkAccentBlue.withAlpha(0x52),
                          AppColors.darkAccentHighlight.withAlpha(0x22),
                          AppColors.darkAccentHighlight.withAlpha(0x00),
                          AppColors.darkAccentHighlight.withAlpha(0x00),
                        ])
              : (subtle
                  ? <Color>[
                      AppColors.glacierBlue.withAlpha(0x10),
                      AppColors.glacierBlue.withAlpha(0x07),
                      AppColors.glacierBlue.withAlpha(0x00),
                    ]
                  : softSheen
                      ? <Color>[
                          AppColors.glacierBlue.withAlpha(0x22),
                          AppColors.glacierBlue.withAlpha(0x10),
                          AppColors.glacierBlue.withAlpha(0x04),
                        ]
                      : <Color>[
                          AppColors.electricCobalt.withAlpha(0x28),
                          AppColors.glacierBlue.withAlpha(0x1C),
                          AppColors.glacierBlue.withAlpha(0x00),
                          AppColors.glacierBlue.withAlpha(0x00),
                        ]),
        ).createShader(rect);
      canvas.drawRect(rect, sheenPaint);

      // 2. Effet de volume bombé (éclat lumineux en haut + léger ombrage doux en bas)
      final volumePaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const <double>[0.0, 0.36, 0.72, 1.0],
          colors: isDark
              ? <Color>[
                  AppColors.pureWhite.withAlpha(subtle ? 0x0C : 0x18),
                  AppColors.pureWhite.withAlpha(0x00),
                  Colors.black.withAlpha(0x00),
                  Colors.black.withAlpha(subtle ? 0x14 : 0x26),
                ]
              : <Color>[
                  AppColors.pureWhite.withAlpha(subtle ? 0x36 : 0x66),
                  AppColors.pureWhite.withAlpha(0x00),
                  AppColors.deepMidnightBlue.withAlpha(0x00),
                  AppColors.deepMidnightBlue.withAlpha(subtle ? 0x0A : 0x14),
                ],
        ).createShader(rect);
      canvas.drawRect(rect, volumePaint);
    }

    final activeShader = shader;
    if (activeShader != null && opacity > 0.002) {
      final effectiveOpacity =
          blueSheen && !subtle ? (opacity + 0.014) : opacity;
      final paint = Paint()
        ..shader = activeShader
        ..color = isDark
            ? AppColors.darkAccentMist
                .withAlpha((effectiveOpacity * 255).round())
            : (blueSheen
                ? AppColors.electricCobalt
                    .withAlpha((effectiveOpacity * 255).round())
                : AppColors.pureWhite
                    .withAlpha((effectiveOpacity * 255).round()))
        ..blendMode = BlendMode.srcOver;

      canvas.drawRect(rect, paint);
    }

    if (blueSheen) {
      // 3. Biseau lumineux intérieur
      final rrect = borderRadius.toRRect(rect).deflate(0.6);
      final bevelPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = subtle ? 0.9 : 1.2
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const <double>[0.0, 0.45, 1.0],
          colors: isDark
              ? <Color>[
                  AppColors.pureWhite.withAlpha(subtle ? 0x18 : 0x2C),
                  AppColors.pureWhite.withAlpha(0x00),
                  Colors.black.withAlpha(subtle ? 0x20 : 0x38),
                ]
              : <Color>[
                  AppColors.pureWhite.withAlpha(subtle ? 0xA8 : 0xEB),
                  AppColors.pureWhite.withAlpha(0x00),
                  AppColors.deepMidnightBlue.withAlpha(subtle ? 0x10 : 0x1A),
                ],
        ).createShader(rect);
      canvas.drawRRect(rrect, bevelPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _NoiseOverlayPainter oldDelegate) {
    return oldDelegate.shader != shader ||
        oldDelegate.opacity != opacity ||
        oldDelegate.blueSheen != blueSheen ||
        oldDelegate.softSheen != softSheen ||
        oldDelegate.subtle != subtle ||
        oldDelegate.isDark != isDark ||
        oldDelegate.paletteVersion != paletteVersion ||
        oldDelegate.borderRadius != borderRadius;
  }
}
