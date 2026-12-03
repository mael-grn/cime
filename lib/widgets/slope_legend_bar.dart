import 'dart:ui';
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/enums/slope_threshold.dart';

/// Barre compacte de légende des pentes (30°-45°) + mention légale IGN obligatoire.
final class SlopeLegendBar extends StatelessWidget {
  const SlopeLegendBar({
    super.key,
    required this.showSlopes,
  });

  final bool showSlopes;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppDimensions.pillRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: AppDimensions.frostedBlurSigma,
          sigmaY: AppDimensions.frostedBlurSigma,
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          color: AppColors.surfaceFrostedCard,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (showSlopes) ...<Widget>[
                for (final threshold in SlopeThreshold.values) ...<Widget>[
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: threshold.color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    threshold.label,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.inkBlack,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
              const Text(
                IgnConfig.attribution,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: AppColors.neutralGray,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
