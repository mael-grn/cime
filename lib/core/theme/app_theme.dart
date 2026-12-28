// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/core/theme/app_typography.dart';

/// Thème global 100 % Flat (zéro élévation, zéro ombre portée).
abstract final class AppTheme {
  static const PageTransitionsTheme _pageTransitions = PageTransitionsTheme(
    builders: <TargetPlatform, PageTransitionsBuilder>{
      TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
    },
  );

  static ThemeData get light => ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        pageTransitionsTheme: _pageTransitions,
        fontFamily: AppTypography.fontFamily,
        scaffoldBackgroundColor: AppColors.obsidianBlack,
        colorScheme: ColorScheme.light(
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
        splashFactory: NoSplash.splashFactory,
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            elevation: 0,
            shadowColor: Colors.transparent,
            backgroundColor: AppColors.pureWhite,
            foregroundColor: AppColors.inkBlack,
            minimumSize: const Size.fromHeight(AppDimensions.buttonHeight),
            shape: const StadiumBorder(),
            textStyle: AppTypography.pillButton,
            animationDuration: Duration.zero,
            overlayColor: const Color(0x33000000),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            animationDuration: Duration.zero,
            overlayColor: const Color(0x33000000),
          ),
        ),
        iconButtonTheme: IconButtonThemeData(
          style: IconButton.styleFrom(
            animationDuration: Duration.zero,
            overlayColor: const Color(0x33000000),
          ),
        ),
        dividerTheme: const DividerThemeData(
          color: Colors.transparent,
          thickness: 0,
          space: 0,
        ),
      );

  static ThemeData get dark => ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        pageTransitionsTheme: _pageTransitions,
        fontFamily: AppTypography.fontFamily,
        scaffoldBackgroundColor: AppColors.darkBackground,
        colorScheme: ColorScheme.dark(
          primary: AppColors.darkAccentBlue,
          surface: AppColors.darkSurface,
          onSurface: AppColors.snowWhite,
        ),
        appBarTheme: const AppBarTheme(
          elevation: 0,
          scrolledUnderElevation: 0,
          backgroundColor: Colors.transparent,
          foregroundColor: AppColors.snowWhite,
          centerTitle: false,
        ),
        splashFactory: NoSplash.splashFactory,
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            elevation: 0,
            shadowColor: Colors.transparent,
            backgroundColor: AppColors.darkAccentBlue,
            foregroundColor: AppColors.pureWhite,
            minimumSize: const Size.fromHeight(AppDimensions.buttonHeight),
            shape: const StadiumBorder(),
            textStyle: AppTypography.pillButton,
            animationDuration: Duration.zero,
            overlayColor: const Color(0x33000000),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            animationDuration: Duration.zero,
            overlayColor: const Color(0x33000000),
          ),
        ),
        iconButtonTheme: IconButtonThemeData(
          style: IconButton.styleFrom(
            animationDuration: Duration.zero,
            overlayColor: const Color(0x33000000),
          ),
        ),
        dividerTheme: const DividerThemeData(
          color: Colors.transparent,
          thickness: 0,
          space: 0,
        ),
      );
}
