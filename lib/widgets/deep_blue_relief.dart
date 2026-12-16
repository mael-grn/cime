import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';

/// Décoration réutilisable pour donner un léger relief bombé aux surfaces et
/// pilules principales (`deepMidnightBlue` en clair, `darkAccentBlue` en sombre).
abstract final class DeepBlueRelief {
  static LinearGradient get reliefGradient => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: const <double>[0.0, 0.48, 1.0],
        colors: <Color>[
          AppColors.deepBlueReliefTop,
          AppColors.deepMidnightBlue,
          AppColors.deepBlueReliefBottom,
        ],
      );

  static LinearGradient get darkReliefGradient => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: const <double>[0.0, 0.48, 1.0],
        colors: <Color>[
          AppColors.darkAccentBlueTop,
          AppColors.darkAccentBlue,
          AppColors.darkAccentBlueBottom,
        ],
      );

  static LinearGradient gradientFor(bool isDark) =>
      isDark ? darkReliefGradient : reliefGradient;

  static BoxDecoration decoration({
    BorderRadius? borderRadius,
    BoxShape shape = BoxShape.rectangle,
    bool withShadow = true,
    bool isDark = false,
  }) {
    return BoxDecoration(
      shape: shape,
      borderRadius: shape == BoxShape.rectangle
          ? (borderRadius ?? BorderRadius.circular(AppDimensions.pillRadius))
          : null,
      gradient: gradientFor(isDark),
      border: Border.all(
        color: AppColors.pureWhite.withAlpha(isDark ? 0x36 : 0x26),
        width: 0.9,
      ),
      boxShadow: withShadow
          ? <BoxShadow>[
              BoxShadow(
                color: isDark
                    ? Colors.black.withAlpha(0x45)
                    : AppColors.obsidianBlack.withAlpha(0x28),
                blurRadius: 8,
                offset: const Offset(0, 3),
                spreadRadius: -2,
              ),
              BoxShadow(
                color: isDark
                    ? Colors.black.withAlpha(0x26)
                    : AppColors.obsidianBlack.withAlpha(0x14),
                blurRadius: 2,
                offset: const Offset(0, 1),
              ),
            ]
          : null,
    );
  }
}
