import 'package:loading_animation_widget/loading_animation_widget.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';

/// Indicateur de chargement unifié Cîme basé sur `threeRotatingDots`.
final class CimeLoader extends StatelessWidget {
  const CimeLoader({
    super.key,
    this.size = 24.0,
    this.color,
  });

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effectiveColor =
        color ?? (isDark ? AppColors.snowWhite : AppColors.deepMidnightBlue);

    return LoadingAnimationWidget.threeRotatingDots(
      color: effectiveColor,
      size: size,
    );
  }
}
