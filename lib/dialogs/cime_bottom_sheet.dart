import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';

/// Composant unique pour toutes les popups ancrées en bas de Cîme :
/// - Arrière-plan très légèrement flouté + bruit fin
/// - Glissement fluide depuis le bas avec léger scaling, sans poignée,
///   avec petite marge latérale/basse et coins inférieurs concentriques.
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

  static const Curve _openCurve = Cubic(0.24, 0.88, 0.28, 1.0);
  static const Curve _closeCurve = Cubic(0.45, 0.0, 0.80, 0.25);

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: _openCurve,
      reverseCurve: _closeCurve,
    );
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final bottomMargin = bottomInset + 12.0;
    // Rayon concentrique adapté aux coins arrondis d'un écran de smartphone moderne
    final bottomCornerRadius = bottomInset > 0 ? 36.0 : 28.0;

    return AnimatedBuilder(
      animation: curved,
      builder: (context, sheetContent) {
        final t = curved.value.clamp(0.0, 1.0);
        final backdropBlur = t * 3.5;
        final scale = ui.lerpDouble(0.88, 1.0, t) ?? 1.0;

        final isDark = Theme.of(context).brightness == Brightness.dark;
        final Widget sheet = Padding(
          padding: EdgeInsets.fromLTRB(12, 0, 12, bottomMargin),
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF131C2E) : AppColors.snowWhite,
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
                      opacity: t * 0.045,
                    ),
                    child: ColoredBox(
                      color: Color.fromARGB((t * 42).round(), 7, 11, 18),
                    ),
                  ),
                ),
              ),
            ),
            // Glissement propre depuis le bas + léger scaling
            Align(
              alignment: Alignment.bottomCenter,
              child: FractionalTranslation(
                translation: Offset(0, 1.0 - t),
                child: Transform.scale(
                  scale: scale,
                  alignment: Alignment.bottomCenter,
                  child: Opacity(
                    opacity: t,
                    child: sheet,
                  ),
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
