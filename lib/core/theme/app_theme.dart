import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/core/theme/app_typography.dart';

/// Thème global 100 % Flat (zéro élévation, zéro ombre portée).
abstract final class AppTheme {
  static ThemeData get light => ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        scaffoldBackgroundColor: AppColors.obsidianBlack,
        colorScheme: const ColorScheme.light(
          primary: AppColors.electricCobalt,
          surface: AppColors.pureWhite,
          onSurface: AppColors.inkBlack,
        ),
        appBarTheme: const AppBarTheme(
          elevation: 0,
          scrolledUnderElevation: 0,
          backgroundColor: Colors.transparent,
          foregroundColor: AppColors.pureWhite,
          centerTitle: false,
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            elevation: 0,
            shadowColor: Colors.transparent,
            backgroundColor: AppColors.pureWhite,
            foregroundColor: AppColors.inkBlack,
            minimumSize: const Size.fromHeight(AppDimensions.buttonHeight),
            shape: const StadiumBorder(),
            textStyle: AppTypography.pillButton,
          ),
        ),
        dividerTheme: const DividerThemeData(
          color: Colors.transparent,
          thickness: 0,
          space: 0,
        ),
      );
}
