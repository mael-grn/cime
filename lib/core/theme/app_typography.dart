import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';

/// Hiérarchie typographique minimaliste (Poppins embarquée hors-ligne).
abstract final class AppTypography {
  static const String fontFamily = 'Poppins';

  static const TextStyle heroNumber = TextStyle(
    fontFamily: fontFamily,
    fontSize: 40,
    fontWeight: FontWeight.w700,
    letterSpacing: -1.4,
    color: AppColors.pureWhite,
    height: 1.05,
  );

  static const TextStyle screenTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 30,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.8,
    height: 1.12,
    color: AppColors.pureWhite,
  );

  static const TextStyle sectionTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 19,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.3,
    color: AppColors.inkBlack,
  );

  static const TextStyle listTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 15,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.1,
    color: AppColors.inkBlack,
  );

  static const TextStyle listValue = TextStyle(
    fontFamily: fontFamily,
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: AppColors.inkBlack,
  );

  static const TextStyle listSubtitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.neutralGray,
  );

  static const TextStyle microAction = TextStyle(
    fontFamily: fontFamily,
    fontSize: 11,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.5,
    color: AppColors.inkBlack,
  );

  static const TextStyle pillButton = TextStyle(
    fontFamily: fontFamily,
    fontSize: 15,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.1,
    color: AppColors.inkBlack,
  );
}
