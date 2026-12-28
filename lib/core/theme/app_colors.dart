// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_color_palettes.dart';
import 'package:cime/enums/app_color_palette.dart';

/// Palette officielle centralisée CIME (mode clair & mode sombre).
/// Toutes les couleurs de l'application sont définies ici.
abstract final class AppColors {
  static AppColorPalette _activePalette = AppColorPalette.glacier;
  static AppPaletteSpec _activeSpec =
      AppColorPalettes.of(AppColorPalette.glacier);
  static AppPaletteSurfaces _activeSurfaces = _activeSpec.buildSurfaces();
  static int _paletteVersion = 0;

  static AppColorPalette get activePalette => _activePalette;
  static int get paletteVersion => _paletteVersion;

  static void setActivePalette(AppColorPalette palette) {
    _activePalette = palette;
    _activeSpec = AppColorPalettes.of(palette);
    _activeSurfaces = _activeSpec.buildSurfaces();
    _paletteVersion++;
  }

  // --- Surfaces & Bases neutres ---
  static const Color obsidianBlack = Color(0xFF070B12);
  static const Color pureWhite = Color(0xFFFFFFFF);
  static const Color snowWhite = Color(0xFFF7F8FA);
  static const Color surfaceFrostedLight = Color(0xCCFFFFFF);
  static const Color surfaceFrostedCard = Color(0xD9FFFFFF);
  static const Color surfaceDarkTranslucent = Color(0x1FFFFFFF);
  static const Color iconContainerLight = Color(0xFFF3F5F8);

  // --- Surfaces & Bases dynamiques (Clair — harmonisées avec la palette active) ---
  static Color get surfaceSoftBottom => _activeSurfaces.surfaceSoftBottom;
  static Color get surfaceBorderLight => _activeSurfaces.surfaceBorderLight;
  static Color get pillIdleLight => _activeSurfaces.pillIdleLight;
  static Color get toggleTrackLight => _activeSurfaces.toggleTrackLight;
  static Color get surfaceElevatedLightTop =>
      _activeSurfaces.surfaceElevatedLightTop;
  static Color get surfaceElevatedLightMid =>
      _activeSurfaces.surfaceElevatedLightMid;
  static Color get surfaceElevatedLightBottom =>
      _activeSurfaces.surfaceElevatedLightBottom;
  static Color get closeButtonLightTop => _activeSurfaces.closeButtonLightTop;
  static Color get closeButtonLightMid => _activeSurfaces.closeButtonLightMid;
  static Color get closeButtonLightBottom =>
      _activeSurfaces.closeButtonLightBottom;
  static Color get inputIdleLightTop => _activeSurfaces.inputIdleLightTop;
  static Color get inputIdleLightBottom => _activeSurfaces.inputIdleLightBottom;
  static Color get inputFocusedLightBottom =>
      _activeSurfaces.inputFocusedLightBottom;
  static Color get chipLightTop => _activeSurfaces.chipLightTop;
  static Color get chipLightBottom => _activeSurfaces.chipLightBottom;

  // --- Surfaces & Bases dynamiques (Sombre — harmonisées avec la palette active) ---
  static Color get darkBackground => _activeSurfaces.darkBackground;
  static Color get darkSurface => _activeSurfaces.darkSurface;
  static Color get darkSurfaceTop => _activeSurfaces.darkSurfaceTop;
  static Color get darkSurfaceBottom => _activeSurfaces.darkSurfaceBottom;
  static Color get darkSurfaceElevatedTop =>
      _activeSurfaces.darkSurfaceElevatedTop;
  static Color get darkSurfaceElevatedMid =>
      _activeSurfaces.darkSurfaceElevatedMid;
  static Color get darkSurfaceElevatedBottom =>
      _activeSurfaces.darkSurfaceElevatedBottom;
  static Color get darkInputIdleTop => _activeSurfaces.darkInputIdleTop;
  static Color get darkInputIdleBottom => _activeSurfaces.darkInputIdleBottom;
  static Color get darkInputFocusedTop => _activeSurfaces.darkInputFocusedTop;
  static Color get darkInputFocusedBottom =>
      _activeSurfaces.darkInputFocusedBottom;
  static Color get darkPillIdle => _activeSurfaces.darkPillIdle;
  static Color get darkDivider => _activeSurfaces.darkDivider;
  static Color get darkToggleTrack => _activeSurfaces.darkToggleTrack;
  static Color get darkSecondaryText => _activeSurfaces.darkSecondaryText;

  // --- Couleurs d'accentuation dynamiques (Clair — pilotées par la palette active) ---
  static Color get deepMidnightBlue => _activeSpec.deep;
  static Color get deepBlueReliefTop => _activeSpec.deepTop;
  static Color get deepBlueReliefBottom => _activeSpec.deepBottom;
  static Color get electricCobalt => _activeSpec.cobalt;
  static Color get cobaltReliefTop => _activeSpec.cobaltTop;
  static Color get cobaltReliefBottom => _activeSpec.cobaltBottom;
  static Color get glacierBlue => _activeSpec.soft;
  static Color get iceMistBlue => _activeSpec.mist;

  // --- Couleurs d'accentuation dynamiques (Sombre — pilotées par la palette active) ---
  static Color get darkAccentBlue => _activeSpec.darkAccent;
  static Color get darkAccentBlueTop => _activeSpec.darkAccentTop;
  static Color get darkAccentBlueBottom => _activeSpec.darkAccentBottom;
  static Color get darkAccentHighlight => _activeSpec.darkHighlight;
  static Color get darkAccentMist => _activeSpec.darkMist;

  // --- Typographie & Sémantique ---
  static const Color inkBlack = Color(0xFF0A0D14);
  static const Color neutralGray = Color(0xFF7A828F);
  static const Color positiveGreen = Color(0xFF16A34A);

  // --- Rouge danger alpin ---
  static const Color dangerRedTop = Color(0xFFC93B4B);
  static const Color dangerRed = Color(0xFFA82636);
  static const Color dangerRedBottom = Color(0xFF841B29);
  static const Color dangerShadow = Color(0xFF4A0E16);

  // --- Seuils de pentes IGN (30°, 35°, 40°, 45°) ---
  static const Color slope30 = Color(0xFFFACC15);
  static const Color slope35 = Color(0xFFF97316);
  static const Color slope40 = Color(0xFFEF4444);
  static const Color slope45 = Color(0xFFA855F7);

  // --- Qualité & Hauteur de neige ---
  static const Color snowDepth5 = Color(0xFFE0F2FE);
  static const Color snowDepth30 = Color(0xFF7DD3FC);
  static const Color snowDepth70 = Color(0xFF0EA5E9);
  static const Color snowDepth120 = Color(0xFF2563EB);
  static const Color snowDepth180 = Color(0xFF4338CA);
  static const Color snowDepth250 = Color(0xFF7C3AED);
  static const Color snowQualityPowder = Color(0xFF38BDF8);
  static const Color snowQualitySettled = Color(0xFF60A5FA);
  static const Color snowQualityPacked = Color(0xFF6366F1);
  static const Color snowQualityHardFrozen = Color(0xFF818CF8);
  static const Color snowQualityCrust = Color(0xFFA855F7);
  static const Color snowQualitySpring = Color(0xFF10B981);
  static const Color snowQualityWet = Color(0xFFF59E0B);

  // --- Grille de téléchargement hors-ligne ---
  static const Color offlineUnselected = Color(0x4864748B);
  static const Color offlineDownloaded = Color(0x7011326E);
  static const Color offlinePendingAdd = Color(0x5C85C7FF);
  static const Color offlinePendingRemove = Color(0x5EEF4444);

  // --- Helpers de thème ---
  static Color scaffoldBg(bool isDark) =>
      isDark ? darkBackground : _activeSurfaces.scaffoldLight;

  static Color primaryText(bool isDark) =>
      isDark ? snowWhite : inkBlack;

  static Color secondaryText(bool isDark) =>
      isDark ? darkSecondaryText : neutralGray;

  static Color primaryAccent(bool isDark) =>
      isDark ? darkAccentBlue : deepMidnightBlue;

  static Color interactiveBlue(bool isDark) =>
      isDark ? darkAccentBlue : electricCobalt;

  static Color accentText(bool isDark) => primaryText(isDark);

  static LinearGradient get frostedMeshGradient => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          obsidianBlack,
          deepMidnightBlue,
          electricCobalt,
          iceMistBlue,
        ],
        stops: const <double>[0.0, 0.35, 0.72, 1.0],
      );
}
