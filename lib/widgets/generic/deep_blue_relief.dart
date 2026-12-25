import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';

/// Décoration flat unifiée pour les surfaces et pilules principales
/// (`deepMidnightBlue` en clair, `darkAccentBlue` en sombre — zéro dégradé, zéro ombre).
abstract final class DeepBlueRelief {
  static Color colorFor(bool isDark) =>
      isDark ? AppColors.darkAccentBlue : AppColors.deepMidnightBlue;

  static BoxDecoration decoration({
    BorderRadius? borderRadius,
    BoxShape shape = BoxShape.rectangle,
    bool withShadow = false,
    bool isDark = false,
  }) {
    return BoxDecoration(
      shape: shape,
      borderRadius: shape == BoxShape.rectangle
          ? (borderRadius ?? BorderRadius.circular(AppDimensions.pillRadius))
          : null,
      color: colorFor(isDark),
    );
  }
}
