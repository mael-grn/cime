import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/widgets/cime_press_darken.dart';

/// Bouton circulaire gris alpin unifié (fermeture des popups, retour sous-pages) :
/// léger relief bombé, biseau lumineux intérieur et retour tactile.
final class CimeCloseButton extends StatefulWidget {
  const CimeCloseButton({
    super.key,
    required this.onTap,
    this.size = 38.0,
    this.icon = Icons.close_rounded,
    this.iconSize = 20.0,
  });

  final VoidCallback onTap;
  final double size;
  final IconData icon;
  final double iconSize;

  /// Distance identique entre le bord haut et le bord droit de toutes les popups.
  static const double cornerInset = 14.0;

  @override
  State<CimeCloseButton> createState() => _CimeCloseButtonState();
}

final class _CimeCloseButtonState extends State<CimeCloseButton> {
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final iconColor = isDark ? AppColors.snowWhite : AppColors.inkBlack;

    return CimePressable(
      onTap: () {
        CimeHaptics.selection();
        widget.onTap();
      },
      child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: isDark
                ? <BoxShadow>[
                    BoxShadow(
                      color: Colors.black.withAlpha(0x38),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                      spreadRadius: -2,
                    ),
                  ]
                : <BoxShadow>[
                    BoxShadow(
                      color: AppColors.deepMidnightBlue.withAlpha(0x18),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                      spreadRadius: -2,
                    ),
                    BoxShadow(
                      color: AppColors.deepMidnightBlue.withAlpha(0x0E),
                      blurRadius: 2,
                      offset: const Offset(0, 1),
                    ),
                  ],
          ),
          child: SizedBox(
            width: widget.size,
            height: widget.size,
            child: ClipOval(
              child: CustomPaint(
                painter: _CloseButtonVolumePainter(isDark: isDark),
                child: Center(
                  child: Icon(
                    widget.icon,
                    size: widget.iconSize,
                    color: iconColor,
                  ),
                ),
              ),
            ),
          ),
        ),
    );
  }
}

final class _CloseButtonVolumePainter extends CustomPainter {
  _CloseButtonVolumePainter({required this.isDark})
      : paletteVersion = AppColors.paletteVersion;

  final bool isDark;
  final int paletteVersion;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;

    // 1. Fond alpin avec léger dégradé de volume harmonisé à la palette active
    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: const <double>[0.0, 0.52, 1.0],
        colors: isDark
            ? <Color>[
                AppColors.darkSurfaceElevatedTop,
                AppColors.darkSurfaceElevatedMid,
                AppColors.darkSurfaceElevatedBottom,
              ]
            : <Color>[
                AppColors.closeButtonLightTop,
                AppColors.closeButtonLightMid,
                AppColors.closeButtonLightBottom,
              ],
      ).createShader(rect);
    canvas.drawRect(rect, fillPaint);

    // 2. Biseau lumineux intérieur pour l'effet de relief
    final center = Offset(size.width * 0.5, size.height * 0.5);
    final radius = (size.shortestSide * 0.5) - 0.65;
    final bevelPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: const <double>[0.0, 0.48, 1.0],
        colors: isDark
            ? <Color>[
                AppColors.pureWhite.withAlpha(0x36),
                AppColors.pureWhite.withAlpha(0x00),
                Colors.black.withAlpha(0x38),
              ]
            : <Color>[
                AppColors.pureWhite.withAlpha(0xCC),
                AppColors.pureWhite.withAlpha(0x00),
                AppColors.deepMidnightBlue.withAlpha(0x22),
              ],
      ).createShader(rect);
    canvas.drawCircle(center, radius, bevelPaint);
  }

  @override
  bool shouldRepaint(covariant _CloseButtonVolumePainter oldDelegate) {
    return oldDelegate.isDark != isDark ||
        oldDelegate.paletteVersion != paletteVersion;
  }
}
