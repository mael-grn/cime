import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/dialogs/cime_sheet_shockwave_painter.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';

/// Composant unique pour toutes les popups ancrées en bas de Cîme :
/// - Arrière-plan très légèrement flouté + bruité
/// - Révélation par onde de choc organique floue et bruitée strictement confinée
///   à la taille de la popup, couplée à un morphisme élastique depuis le bas centré
/// - Carte flottante sans poignée, avec petite marge latérale/basse et
///   rayons inférieurs concentriques aux coins de l'écran du téléphone.
abstract final class CimeBottomSheet {
  static Future<T?> show<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    bool barrierDismissible = true,
  }) {
    NoiseTextureCache.load();
    return showGeneralDialog<T>(
      context: context,
      barrierDismissible: barrierDismissible,
      barrierLabel: 'Fermer',
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 580),
      pageBuilder: (dialogContext, _, _) => builder(dialogContext),
      transitionBuilder: (dialogContext, animation, _, child) {
        return _AnimatedBottomPopup(
          animation: animation,
          barrierDismissible: barrierDismissible,
          child: child,
        );
      },
    );
  }
}

final class _AnimatedBottomPopup extends StatelessWidget {
  const _AnimatedBottomPopup({
    required this.animation,
    required this.barrierDismissible,
    required this.child,
  });

  final Animation<double> animation;
  final bool barrierDismissible;
  final Widget child;

  static const Curve _openCurve = Cubic(0.18, 0.96, 0.28, 1.0);
  static const Curve _closeCurve = Cubic(0.52, 0.0, 0.82, 0.24);

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: _openCurve,
      reverseCurve: _closeCurve,
    );
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final bottomMargin = math.max(12.0, bottomInset * 0.45);
    // Rayon concentrique adapté aux coins arrondis d'un écran de smartphone moderne
    final bottomCornerRadius = bottomInset > 0 ? 36.0 : 28.0;

    return AnimatedBuilder(
      animation: curved,
      builder: (context, sheetContent) {
        final t = curved.value.clamp(0.0, 1.0);
        final transient = math.sin(t * math.pi);
        final backdropBlur = t * 3.5;

        // Déformation élastique (squash & stretch organique) couplée à la vague :
        // la popup s'étire vers le haut pendant l'onde puis se pose avec souplesse.
        final easeX = 1.0 - math.pow(1.0 - t, 3.8).toDouble();
        final easeY = 1.0 - math.pow(1.0 - t, 3.0).toDouble();
        final scaleX = (0.72 + 0.28 * easeX - 0.018 * transient * (1.0 - t))
            .clamp(0.001, 1.04);
        final scaleY = (0.58 + 0.42 * easeY + 0.022 * transient * t)
            .clamp(0.001, 1.04);
        final liftY = (1.0 - easeY) * 16.0;
        final sheetBlur = math.pow(1.0 - t, 1.7).toDouble() * 9.5;

        final cardRadius = BorderRadius.vertical(
          top: const Radius.circular(AppDimensions.sheetTopRadius),
          bottom: Radius.circular(bottomCornerRadius),
        );

        // Carte révélée exactement par le front d'onde (clippé à sa forme finale).
        Widget revealedCard = ClipPath(
          clipper: CimeWaveRevealClipper(progress: t),
          child: ColoredBox(
            color: AppColors.snowWhite,
            child: SizedBox(
              width: double.infinity,
              child: MediaQuery.removePadding(
                context: context,
                removeBottom: true,
                child: Material(
                  color: Colors.transparent,
                  child: sheetContent,
                ),
              ),
            ),
          ),
        );

        if (sheetBlur > 0.25) {
          revealedCard = ImageFiltered(
            imageFilter: ui.ImageFilter.blur(
              sigmaX: sheetBlur,
              sigmaY: sheetBlur,
              tileMode: ui.TileMode.decal,
            ),
            child: revealedCard,
          );
        }

        // L'unique crête d'onde floue + bruitée est peinte par-dessus,
        // strictement confinée à l'intérieur des coins arrondis de la popup.
        final Widget sheet = Padding(
          padding: EdgeInsets.fromLTRB(12, 0, 12, bottomMargin),
          child: ClipRRect(
            borderRadius: cardRadius,
            child: CustomPaint(
              foregroundPainter: CimeSheetWaveCrestPainter(
                progress: t,
                noiseImage: NoiseTextureCache.cached,
              ),
              child: revealedCard,
            ),
          ),
        );

        return Stack(
          children: <Widget>[
            // Arrière-plan très légèrement flouté + bruit fin
            Positioned.fill(
              child: GestureDetector(
                onTap: barrierDismissible
                    ? () => Navigator.of(context).maybePop()
                    : null,
                behavior: HitTestBehavior.opaque,
                child: BackdropFilter(
                  filter: ui.ImageFilter.blur(
                    sigmaX: backdropBlur,
                    sigmaY: backdropBlur,
                  ),
                  child: CustomPaint(
                    painter: _BackdropNoisePainter(
                      image: NoiseTextureCache.cached,
                      opacity: (t * 0.045) + (transient * 0.045),
                    ),
                    child: ColoredBox(
                      color: Color.fromARGB((t * 42).round(), 7, 11, 18),
                    ),
                  ),
                ),
              ),
            ),
            // Popup révélée par la vague + morphisme élastique depuis le bas centré
            if (t > 0.002)
              Align(
                alignment: Alignment.bottomCenter,
                child: Transform.translate(
                  offset: Offset(0, liftY),
                  child: Transform(
                    alignment: Alignment.bottomCenter,
                    transform: Matrix4.diagonal3Values(scaleX, scaleY, 1.0),
                    child: sheet,
                  ),
                ),
              ),
          ],
        );
      },
      child: child,
    );
  }
}

final class _BackdropNoisePainter extends CustomPainter {
  const _BackdropNoisePainter({
    required this.image,
    required this.opacity,
  });

  final ui.Image? image;
  final double opacity;

  static final Float64List _matrix = Float64List.fromList(const <double>[
    0.5, 0, 0, 0,
    0, 0.5, 0, 0,
    0, 0, 1, 0,
    0, 0, 0, 1,
  ]);

  @override
  void paint(Canvas canvas, Size size) {
    final img = image;
    if (img == null || opacity <= 0.005 || size.isEmpty) return;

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
        ..color = Color.fromARGB((opacity * 255).round(), 255, 255, 255),
    );
  }

  @override
  bool shouldRepaint(covariant _BackdropNoisePainter oldDelegate) {
    return oldDelegate.image != image || oldDelegate.opacity != opacity;
  }
}
