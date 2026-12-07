import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';

/// Composant unique pour toutes les popups ancrées en bas de Cîme :
/// - Arrière-plan très légèrement flouté + bruité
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
      transitionDuration: const Duration(milliseconds: 440),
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

  static const Curve _curve = Cubic(0.18, 1.0, 0.30, 1.0);

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: _curve,
      reverseCurve: Curves.easeInCubic,
    );
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final bottomMargin = math.max(12.0, bottomInset * 0.45);
    // Rayon concentrique adapté aux coins arrondis d'un écran de smartphone moderne
    final bottomCornerRadius = bottomInset > 0 ? 36.0 : 28.0;

    return AnimatedBuilder(
      animation: curved,
      builder: (context, sheetContent) {
        final t = curved.value;
        final transient = math.sin(t * math.pi);
        final backdropBlur = t * 3.5;
        final sheetBlur = (1.0 - t) * 9.0;

        Widget sheet = Padding(
          padding: EdgeInsets.fromLTRB(12, 0, 12, bottomMargin),
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppColors.snowWhite,
              borderRadius: BorderRadius.vertical(
                top: const Radius.circular(AppDimensions.sheetTopRadius),
                bottom: Radius.circular(bottomCornerRadius),
              ),
            ),
            child: MediaQuery.removePadding(
              context: context,
              removeBottom: true,
              child: Material(
                color: Colors.transparent,
                child: sheetContent,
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
                    painter: _SheetTransitionNoisePainter(
                      image: NoiseTextureCache.cached,
                      opacity: (t * 0.05) + (transient * 0.08),
                    ),
                    child: ColoredBox(
                      color: Color.fromARGB((t * 42).round(), 7, 11, 18),
                    ),
                  ),
                ),
              ),
            ),
            // Popup flottante surgissant depuis le bas
            Align(
              alignment: Alignment.bottomCenter,
              child: FractionalTranslation(
                translation: Offset(0, 1.0 - t),
                child: Opacity(
                  opacity: t.clamp(0.0, 1.0),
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

final class _SheetTransitionNoisePainter extends CustomPainter {
  const _SheetTransitionNoisePainter({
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
  bool shouldRepaint(covariant _SheetTransitionNoisePainter oldDelegate) {
    return oldDelegate.image != image || oldDelegate.opacity != opacity;
  }
}
