import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';

/// Hiérarchie typographique minimaliste (sans-serif géométrique).
abstract final class AppTypography {
  static const TextStyle heroNumber = TextStyle(
    fontSize: 38,
    fontWeight: FontWeight.w500,
    letterSpacing: -1.0,
    color: AppColors.pureWhite,
    height: 1.1,
  );

  static const TextStyle screenTitle = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.5,
    height: 1.15,
    color: AppColors.pureWhite,
  );

  static const TextStyle sectionTitle = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w600,
    color: AppColors.inkBlack,
  );

  static const TextStyle listTitle = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w500,
    color: AppColors.inkBlack,
  );

  static const TextStyle listValue = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: AppColors.inkBlack,
  );

  static const TextStyle listSubtitle = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.neutralGray,
  );

  static const TextStyle microAction = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.5,
    color: AppColors.inkBlack,
  );

  static const TextStyle pillButton = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: AppColors.inkBlack,
  );
}
