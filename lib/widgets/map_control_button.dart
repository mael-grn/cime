import 'dart:ui';
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';

/// Bouton tactile large (48x48) utilisable avec des gants sur l'écran carte.
final class MapControlButton extends StatelessWidget {
  const MapControlButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.isActive = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final bgColor = isActive ? AppColors.inkBlack : AppColors.surfaceFrostedCard;
    final fgColor = isActive ? AppColors.pureWhite : AppColors.inkBlack;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: AppDimensions.frostedBlurSigma,
            sigmaY: AppDimensions.frostedBlurSigma,
          ),
          child: Container(
            width: 48,
            height: 48,
            color: bgColor,
            child: Icon(icon, color: fgColor, size: 22),
          ),
        ),
      ),
    );
  }
}
