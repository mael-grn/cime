import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';

/// Conteneur d'informations réutilisable (style panneau de stats des popups CIME).
final class CimeInfoPanel extends StatelessWidget {
  const CimeInfoPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    this.alignment,
    this.borderRadius = 24.0,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final AlignmentGeometry? alignment;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? <Color>[
                  AppColors.darkSurfaceElevatedMid,
                  AppColors.darkSurfaceBottom,
                ]
              : <Color>[
                  AppColors.chipLightTop,
                  AppColors.chipLightBottom,
                ],
        ),
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: AppColors.pureWhite.withAlpha(isDark ? 0x26 : 0xCC),
          width: 0.9,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: isDark
                ? Colors.black.withAlpha(0x36)
                : AppColors.deepMidnightBlue.withAlpha(0x12),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: padding,
      alignment: alignment,
      child: child,
    );
  }
}
