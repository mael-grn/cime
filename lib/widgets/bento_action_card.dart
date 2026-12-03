import 'dart:ui';
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/core/theme/app_typography.dart';

/// Carte d'action rapide Bento en verre dépoli (DESIGN.md).
final class BentoActionCard extends StatelessWidget {
  const BentoActionCard({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppDimensions.bentoRadius),
          child: BackdropFilter(
            filter: ImageFilter.blur(
              sigmaX: AppDimensions.frostedBlurSigma,
              sigmaY: AppDimensions.frostedBlurSigma,
            ),
            child: Container(
              height: AppDimensions.bentoHeight,
              padding: const EdgeInsets.all(AppDimensions.bentoPadding),
              decoration: BoxDecoration(
                color: AppColors.surfaceFrostedCard,
                borderRadius: BorderRadius.circular(AppDimensions.bentoRadius),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    width: AppDimensions.bentoIconBox,
                    height: AppDimensions.bentoIconBox,
                    decoration: BoxDecoration(
                      color: AppColors.inkBlack,
                      borderRadius: BorderRadius.circular(
                        AppDimensions.bentoIconRadius,
                      ),
                    ),
                    child: Icon(
                      icon,
                      color: AppColors.pureWhite,
                      size: AppDimensions.bentoIconSize,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    label.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.microAction,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
