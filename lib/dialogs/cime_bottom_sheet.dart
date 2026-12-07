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
/// - Onde de choc floue et bruitée partant du bas centré
/// - Morphisme de la carte depuis scale 0 en bas centré (rayons + proportions + flou)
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
      transitionDuration: const Duration(milliseconds: 540),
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

  static const Curve _openCurve = Cubic(0.16, 1.0, 0.30, 1.0);
  static const Curve _closeCurve = Cubic(0.55, 0.0, 0.85, 0.25);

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
        final rawT = animation.value.clamp(0.0, 1.0);
        final transient = math.sin(t * math.pi);
        final backdropBlur = t * 3.5;

        // Morphisme organique depuis scale 0 en bas centré :
        // la largeur s'ouvre légèrement avant la hauteur pour un effet vague/bulle.
        final scaleX = Curves.easeOutQuart.transform(t);
        final scaleY = Curves.easeOutCubic.transform(t);
        final topRadius = ui.lerpDouble(96.0, AppDimensions.sheetTopRadius, t) ??
            AppDimensions.sheetTopRadius;
        final bottomRadius =
            ui.lerpDouble(96.0, bottomCornerRadius, t) ?? bottomCornerRadius;
        final sheetBlur = math.pow(1.0 - t, 1.5).toDouble() * 12.0;

        // Le contenu se matérialise dès que la forme a pris corps (évite l'écrasement).
        final contentOpacity = ((t - 0.22) / 0.58).clamp(0.0, 1.0);

        Widget sheet = Padding(
          padding: EdgeInsets.fromLTRB(12, 0, 12, bottomMargin),
          child: ClipRRect(
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(topRadius),
              bottom: Radius.circular(bottomRadius),
            ),
            child: ColoredBox(
              color: AppColors.snowWhite,
              child: CustomPaint(
                foregroundPainter: transient > 0.01
                    ? _SheetSurfaceNoisePainter(
                        image: NoiseTextureCache.cached,
                        opacity: transient * 0.09,
                      )
                    : null,
                child: SizedBox(
                  width: double.infinity,
                  child: MediaQuery.removePadding(
                    context: context,
                    removeBottom: true,
                    child: Material(
                      color: Colors.transparent,
                      child: Opacity(
                        opacity: contentOpacity,
                        child: sheetContent,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        if (sheetBlur > 0.25) {
          sheet = ImageFiltered(
            imageFilter: ui.ImageFilter.blur(
              sigmaX: sheetBlur,
              sigmaY: sheetBlur,
              tileMode: ui.TileMode.decal,
            ),
            child: sheet,
          );
        }

        return Stack(
          children: <Widget>[
            // 1. Arrière-plan très légèrement flouté + bruit fin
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
                    painter: _SheetSurfaceNoisePainter(
                      image: NoiseTextureCache.cached,
                      opacity: (t * 0.045) + (transient * 0.06),
                    ),
                    child: ColoredBox(
                      color: Color.fromARGB((t * 42).round(), 7, 11, 18),
                    ),
                  ),
                ),
              ),
            ),
            // 2. Onde de choc floue et bruitée rayonnant depuis le bas centré
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: CimeSheetShockwavePainter(
                    progress: rawT,
                    bottomOriginOffset: bottomMargin,
                    noiseImage: NoiseTextureCache.cached,
                  ),
                ),
              ),
            ),
            // 3. Popup morphée depuis scale 0 en bas centré
            if (t > 0.002)
              Align(
                alignment: Alignment.bottomCenter,
                child: Transform(
                  alignment: Alignment.bottomCenter,
                  transform: Matrix4.diagonal3Values(
                    scaleX.clamp(0.001, 1.0),
                    scaleY.clamp(0.001, 1.0),
                    1.0,
                  ),
                  child: Opacity(
                    opacity: (t * 1.45).clamp(0.0, 1.0),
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

final class _SheetSurfaceNoisePainter extends CustomPainter {
  const _SheetSurfaceNoisePainter({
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
  bool shouldRepaint(covariant _SheetSurfaceNoisePainter oldDelegate) {
    return oldDelegate.image != image || oldDelegate.opacity != opacity;
  }
}
