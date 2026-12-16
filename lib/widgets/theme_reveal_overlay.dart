import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/theme_controller.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/enums/app_color_palette.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';

/// Enveloppe l'application entière (via `MaterialApp.builder`) afin d'animer
/// chaque changement de thème par un voile dégradé organique montant depuis
/// le bas de l'écran : fondu progressif large (sans coupure nette), légère
/// déformation vers le haut de l'ancien thème et grain bruité GPU subtil.
final class ThemeRevealOverlay extends StatefulWidget {
  const ThemeRevealOverlay({
    super.key,
    required this.themeController,
    required this.child,
  });

  final ThemeController themeController;
  final Widget child;

  /// Change le thème avec une transition fluide depuis le bas de l'écran.
  static Future<void> changeTheme(
    BuildContext context,
    ThemeMode mode,
  ) async {
    final state = context.findAncestorStateOfType<_ThemeRevealOverlayState>();
    if (state != null) {
      await state._changeTheme(mode);
    }
  }

  /// Change la palette de couleurs avec la même transition fluide depuis le bas.
  static Future<void> changeColorPalette(
    BuildContext context,
    AppColorPalette palette,
  ) async {
    final state = context.findAncestorStateOfType<_ThemeRevealOverlayState>();
    if (state != null) {
      await state._changeColorPalette(palette);
    }
  }

  @override
  State<ThemeRevealOverlay> createState() => _ThemeRevealOverlayState();
}

final class _ThemeRevealOverlayState extends State<ThemeRevealOverlay>
    with SingleTickerProviderStateMixin {
  static const Curve _revealCurve = Cubic(0.22, 0.86, 0.30, 1.0);

  final GlobalKey _boundaryKey = GlobalKey();
  late final AnimationController _controller;
  ui.Image? _snapshot;

  @override
  void initState() {
    super.initState();
    NoiseTextureCache.load();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 680),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          _clearSnapshot();
        }
      });
  }

  void _clearSnapshot() {
    final old = _snapshot;
    if (old == null) return;
    _snapshot = null;
    if (mounted) {
      setState(() {});
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  Future<void> _changeTheme(ThemeMode mode) async {
    if (widget.themeController.themeMode == mode) return;
    await _runReveal(() => widget.themeController.setThemeMode(mode));
  }

  Future<void> _changeColorPalette(AppColorPalette palette) async {
    if (widget.themeController.colorPalette == palette) return;
    await _runReveal(() => widget.themeController.setColorPalette(palette));
  }

  Future<void> _runReveal(VoidCallback applyChange) async {
    ui.Image? captured;
    try {
      final renderObj = _boundaryKey.currentContext?.findRenderObject();
      if (renderObj is RenderRepaintBoundary) {
        // Ratio plafonné à 1.25x pour une capture GPU quasi instantanée
        // (4x moins de VRAM et zéro saccade sur la 1ère frame).
        final dpr = MediaQuery.devicePixelRatioOf(context).clamp(1.0, 1.25);
        captured = await renderObj.toImage(pixelRatio: dpr);
      }
    } catch (_) {
      captured = null;
    }

    if (!mounted) {
      captured?.dispose();
      return;
    }

    if (captured == null) {
      applyChange();
      return;
    }

    final previous = _snapshot;
    _controller.stop();
    setState(() {
      _snapshot = captured;
    });
    if (previous != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => previous.dispose());
    }

    applyChange();
    _controller.forward(from: 0.0);
  }

  @override
  void dispose() {
    _controller.dispose();
    _snapshot?.dispose();
    _snapshot = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDarkNow = Theme.of(context).brightness == Brightness.dark;

    return Stack(
      children: <Widget>[
        RepaintBoundary(
          key: _boundaryKey,
          child: widget.child,
        ),
        if (_snapshot != null)
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final img = _snapshot;
                  if (img == null) return const SizedBox.shrink();
                  final t = _revealCurve.transform(
                    _controller.value.clamp(0.0, 1.0),
                  );
                  return CustomPaint(
                    painter: _SoftWarpRevealPainter(
                      oldThemeSnapshot: img,
                      noiseShader: NoiseTextureCache.shader,
                      progress: t,
                      isDarkTarget: isDarkNow,
                    ),
                  );
                },
              ),
            ),
          ),
      ],
    );
  }
}

final class _SoftWarpRevealPainter extends CustomPainter {
  const _SoftWarpRevealPainter({
    required this.oldThemeSnapshot,
    required this.noiseShader,
    required this.progress,
    required this.isDarkTarget,
  });

  final ui.Image oldThemeSnapshot;
  final ui.ImageShader? noiseShader;
  final double progress;
  final bool isDarkTarget;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || progress >= 1.0) return;

    final bell = math.sin(progress * math.pi);
    final bandHeight = (size.height * 0.24).clamp(140.0, 240.0);

    // Le front de dégradé démarre sous le bas de l'écran et sort au-dessus du haut.
    final centerY =
        (size.height + bandHeight * 0.5) * (1.0 - progress) -
        (bandHeight * 0.5) * progress;
    final fadeTop = centerY - bandHeight * 0.5;
    final fadeBottom = centerY + bandHeight * 0.5;

    final dst = Offset.zero & size;
    final src = Rect.fromLTWH(
      0,
      0,
      oldThemeSnapshot.width.toDouble(),
      oldThemeSnapshot.height.toDouble(),
    );

    // 1. Ancien thème avec légère déformation organique (étirement vertical
    //    et dérive vers le haut) + masque dégradé doux (`BlendMode.dstOut`).
    canvas.saveLayer(dst, Paint());

    canvas.save();
    final scaleX = 1.0 + 0.018 * bell;
    final scaleY = 1.0 + 0.036 * bell;
    final driftY = -22.0 * progress;
    canvas.translate(size.width * 0.5, size.height * 0.5 + driftY);
    canvas.scale(scaleX, scaleY);
    canvas.translate(-size.width * 0.5, -size.height * 0.5);
    canvas.drawImageRect(
      oldThemeSnapshot,
      src,
      dst,
      Paint()..filterQuality = FilterQuality.low,
    );
    canvas.restore();

    // Efface progressivement le bas de l'ancien thème avec un large dégradé doux.
    final topStop = (fadeTop / size.height).clamp(0.0, 1.0);
    final midStop = (centerY / size.height).clamp(topStop, 1.0);
    final bottomStop = (fadeBottom / size.height).clamp(midStop, 1.0);
    canvas.drawRect(
      dst,
      Paint()
        ..blendMode = BlendMode.dstOut
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: <double>[topStop, midStop, bottomStop],
          colors: <Color>[
            Colors.transparent,
            Colors.black.withAlpha(0x99),
            Colors.black,
          ],
        ).createShader(dst),
    );
    canvas.restore();

    if (bell <= 0.02) return;

    // 2. Voile dégradé teinté + grain bruité GPU uniquement dans la bande de fondu
    //    (zéro MaskFilter.blur coûteux).
    final bandRect = Rect.fromLTWH(0, fadeTop, size.width, bandHeight);
    final tintColor = isDarkTarget
        ? AppColors.darkAccentHighlight
        : AppColors.glacierBlue;

    canvas.drawRect(
      bandRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const <double>[0.0, 0.5, 1.0],
          colors: <Color>[
            tintColor.withAlpha(0x00),
            tintColor.withAlpha((0x30 * bell).round()),
            tintColor.withAlpha(0x00),
          ],
        ).createShader(bandRect),
    );

    final shader = noiseShader;
    if (shader != null) {
      canvas.saveLayer(bandRect, Paint());
      canvas.drawRect(
        bandRect,
        Paint()
          ..shader = shader
          ..color = (isDarkTarget
                  ? AppColors.darkAccentMist
                  : AppColors.pureWhite)
              .withAlpha((0x2C * bell).round()),
      );
      canvas.drawRect(
        bandRect,
        Paint()
          ..blendMode = BlendMode.dstIn
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: <double>[0.0, 0.5, 1.0],
            colors: <Color>[
              Colors.transparent,
              Colors.black,
              Colors.transparent,
            ],
          ).createShader(bandRect),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _SoftWarpRevealPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.oldThemeSnapshot != oldThemeSnapshot ||
        oldDelegate.noiseShader != noiseShader ||
        oldDelegate.isDarkTarget != isDarkTarget;
  }
}
