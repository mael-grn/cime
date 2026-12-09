import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/dialogs/morph_sheet_render_widget.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';

/// Composant unique pour toutes les popups ancrées en bas de Cîme :
/// - Arrière-plan très légèrement flouté + bruit fin
/// - Ouverture classique (glissement depuis le bas) OU morphisme ultra-fluide
///   depuis un bouton source ([morphFromRect] + [morphOriginIcon]).
abstract final class CimeBottomSheet {
  /// Récupère le rectangle global d'un widget identifié par [key] pour lancer
  /// une ouverture en morphisme directement depuis ce bouton.
  static Rect? rectFromKey(GlobalKey key) {
    final renderObject = key.currentContext?.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return null;
    return renderObject.localToGlobal(Offset.zero) & renderObject.size;
  }

  static Future<T?> show<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    bool barrierDismissible = true,
    Rect? morphFromRect,
    IconData? morphOriginIcon,
  }) {
    NoiseTextureCache.load();
    final isMorph = morphFromRect != null;
    return Navigator.of(context, rootNavigator: true).push<T>(
      PageRouteBuilder<T>(
        opaque: false,
        barrierDismissible: barrierDismissible,
        barrierLabel: 'Fermer',
        barrierColor: Colors.transparent,
        transitionDuration: Duration(milliseconds: isMorph ? 460 : 440),
        reverseTransitionDuration: Duration(milliseconds: isMorph ? 340 : 280),
        pageBuilder: (dialogContext, _, _) => builder(dialogContext),
        transitionsBuilder: (dialogContext, animation, _, child) {
          return _AnimatedBottomPopup(
            animation: animation,
            barrierDismissible: barrierDismissible,
            morphFromRect: morphFromRect,
            morphOriginIcon: morphOriginIcon,
            child: child,
          );
        },
      ),
    );
  }
}

final class _AnimatedBottomPopup extends StatelessWidget {
  const _AnimatedBottomPopup({
    required this.animation,
    required this.barrierDismissible,
    required this.morphFromRect,
    required this.morphOriginIcon,
    required this.child,
  });

  final Animation<double> animation;
  final bool barrierDismissible;
  final Rect? morphFromRect;
  final IconData? morphOriginIcon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final sourceRect = morphFromRect;
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final bottomMargin = bottomInset + 12.0;
    // Rayon concentrique adapté aux coins arrondis d'un écran de smartphone moderne
    final bottomCornerRadius = bottomInset > 0 ? 36.0 : 28.0;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final destWidth = (screenWidth - 24.0).clamp(0.0, double.infinity);

    final Widget wrappedContent = RepaintBoundary(
      child: MediaQuery.removePadding(
        context: context,
        removeBottom: true,
        child: Material(
          color: Colors.transparent,
          child: child,
        ),
      ),
    );

    return AnimatedBuilder(
      animation: animation,
      builder: (context, sheetContent) {
        final rawT = animation.value.clamp(0.0, 1.0);
        final isReversing = animation.status == AnimationStatus.reverse;
        final t = (isReversing
                ? AppAnimations.appleReverseCurve.transform(rawT)
                : AppAnimations.appleCurve.transform(rawT))
            .clamp(0.0, 1.0);
        final backdropBlur = t * 3.5;
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final surfaceColor =
            isDark ? const Color(0xFF131C2E) : AppColors.snowWhite;

        return Stack(
          children: <Widget>[
            // Arrière-plan très légèrement flouté + bruit fin
            Positioned.fill(
              child: GestureDetector(
                onTap: barrierDismissible
                    ? () => Navigator.of(context).maybePop()
                    : null,
                behavior: HitTestBehavior.opaque,
                child: backdropBlur > 0.05
                    ? BackdropFilter(
                        filter: ui.ImageFilter.blur(
                          sigmaX: backdropBlur,
                          sigmaY: backdropBlur,
                        ),
                        child: CustomPaint(
                          painter: _BackdropNoisePainter(
                            image: NoiseTextureCache.cached,
                            opacity: t * 0.045,
                          ),
                          child: ColoredBox(
                            color: Color.fromARGB((t * 42).round(), 7, 11, 18),
                          ),
                        ),
                      )
                    : const SizedBox.expand(),
              ),
            ),
            if (sourceRect != null)
              Positioned.fill(
                child: MorphSheetRenderWidget(
                  progress: t,
                  sourceRect: sourceRect,
                  destWidth: destWidth,
                  bottomMargin: bottomMargin,
                  topCornerRadius: AppDimensions.sheetTopRadius,
                  bottomCornerRadius: bottomCornerRadius,
                  surfaceColor: surfaceColor,
                  originIcon: morphOriginIcon,
                  originIconColor: AppColors.inkBlack,
                  child: sheetContent,
                ),
              )
            else
              Align(
                alignment: Alignment.bottomCenter,
                child: FractionalTranslation(
                  translation: Offset(0, 1.0 - t),
                  child: Transform.scale(
                    scale: ui.lerpDouble(0.88, 1.0, t) ?? 1.0,
                    alignment: Alignment.bottomCenter,
                    child: Opacity(
                      opacity: t,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(12, 0, 12, bottomMargin),
                        child: Container(
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: surfaceColor,
                            borderRadius: BorderRadius.vertical(
                              top: const Radius.circular(
                                AppDimensions.sheetTopRadius,
                              ),
                              bottom: Radius.circular(bottomCornerRadius),
                            ),
                          ),
                          child: sheetContent,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
      child: wrappedContent,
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
