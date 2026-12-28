// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/enums/app_color_palette.dart';

/// Définition complète des nuances clair & sombre d'une palette d'accentuation.
final class AppPaletteSpec {
  const AppPaletteSpec({
    required this.deep,
    required this.deepTop,
    required this.deepBottom,
    required this.cobalt,
    required this.cobaltTop,
    required this.cobaltBottom,
    required this.soft,
    required this.mist,
    required this.darkAccent,
    required this.darkAccentTop,
    required this.darkAccentBottom,
    required this.darkHighlight,
    required this.darkMist,
  });

  // Nuances mode clair
  final Color deep;
  final Color deepTop;
  final Color deepBottom;
  final Color cobalt;
  final Color cobaltTop;
  final Color cobaltBottom;
  final Color soft;
  final Color mist;

  // Nuances mode sombre
  final Color darkAccent;
  final Color darkAccentTop;
  final Color darkAccentBottom;
  final Color darkHighlight;
  final Color darkMist;

  Color previewColor(bool isDark) => isDark ? darkHighlight : cobalt;

  /// Calcule les surfaces claires et sombres harmonisées avec cette palette.
  AppPaletteSurfaces buildSurfaces() => AppPaletteSurfaces.fromSpec(this);

  /// Construit une palette complète clair + sombre à partir des 8 tons
  /// Android Material You `system_accent1_100` .. `system_accent1_800`.
  factory AppPaletteSpec.fromAndroidAccentTones(List<int> tones) {
    final t100 = Color(tones[0]);
    final t200 = Color(tones[1]);
    final t300 = Color(tones[2]);
    final t400 = Color(tones[3]);
    final t500 = Color(tones[4]);
    final t600 = Color(tones[5]);
    final t700 = Color(tones[6]);
    final t800 = Color(tones[7]);

    return AppPaletteSpec(
      deep: t600,
      deepTop: t500,
      deepBottom: t700,
      cobalt: t500,
      cobaltTop: t400,
      cobaltBottom: t600,
      soft: t300,
      mist: t100,
      darkAccent: t700,
      darkAccentTop: t600,
      darkAccentBottom: t800,
      darkHighlight: t400,
      darkMist: t200,
    );
  }
}

/// Catalogue centralisé de toutes les palettes d'accentuation (clair + sombre).
abstract final class AppColorPalettes {
  static const AppPaletteSpec _glacier = AppPaletteSpec(
    deep: Color(0xFF1C5A8A),
    deepTop: Color(0xFF2B73AB),
    deepBottom: Color(0xFF134268),
    cobalt: Color(0xFF2478B8),
    cobaltTop: Color(0xFF3E93D4),
    cobaltBottom: Color(0xFF1A5C91),
    soft: Color(0xFF6BAAD8),
    mist: Color(0xFFC2E0F6),
    darkAccent: Color(0xFF225480),
    darkAccentTop: Color(0xFF2F6B9E),
    darkAccentBottom: Color(0xFF153858),
    darkHighlight: Color(0xFF4C92CC),
    darkMist: Color(0xFF9AC7E8),
  );

  static const Map<AppColorPalette, AppPaletteSpec> specs =
      <AppColorPalette, AppPaletteSpec>{
    AppColorPalette.glacier: _glacier,
    AppColorPalette.granit: AppPaletteSpec(
      deep: Color(0xFF5A493D),
      deepTop: Color(0xFF756051),
      deepBottom: Color(0xFF40332A),
      cobalt: Color(0xFF786252),
      cobaltTop: Color(0xFF947B69),
      cobaltBottom: Color(0xFF5C4A3D),
      soft: Color(0xFFA89282),
      mist: Color(0xFFE0D5CC),
      darkAccent: Color(0xFF524237),
      darkAccentTop: Color(0xFF6B5749),
      darkAccentBottom: Color(0xFF362B23),
      darkHighlight: Color(0xFF997E6B),
      darkMist: Color(0xFFCBBBA8),
    ),
    AppColorPalette.sauge: AppPaletteSpec(
      deep: Color(0xFF246B5C),
      deepTop: Color(0xFF348775),
      deepBottom: Color(0xFF184D42),
      cobalt: Color(0xFF2F8A76),
      cobaltTop: Color(0xFF47A691),
      cobaltBottom: Color(0xFF22695A),
      soft: Color(0xFF72B8A8),
      mist: Color(0xFFC4E8DF),
      darkAccent: Color(0xFF225C4F),
      darkAccentTop: Color(0xFF2E7868),
      darkAccentBottom: Color(0xFF143B32),
      darkHighlight: Color(0xFF4BA894),
      darkMist: Color(0xFF9BD4C7),
    ),
    AppColorPalette.alpenglow: AppPaletteSpec(
      deep: Color(0xFF9E2F50),
      deepTop: Color(0xFFBD4266),
      deepBottom: Color(0xFF751F39),
      cobalt: Color(0xFFC23E65),
      cobaltTop: Color(0xFFDB5A80),
      cobaltBottom: Color(0xFF962B4B),
      soft: Color(0xFFDE7C99),
      mist: Color(0xFFF5CBD7),
      darkAccent: Color(0xFF7D2540),
      darkAccentTop: Color(0xFF9E3354),
      darkAccentBottom: Color(0xFF541629),
      darkHighlight: Color(0xFFD4557B),
      darkMist: Color(0xFFE8A2B7),
    ),
    AppColorPalette.ocre: AppPaletteSpec(
      deep: Color(0xFFA65B1C),
      deepTop: Color(0xFFC4712B),
      deepBottom: Color(0xFF7A4111),
      cobalt: Color(0xFFC77228),
      cobaltTop: Color(0xFFDE8B43),
      cobaltBottom: Color(0xFF9C561B),
      soft: Color(0xFFDEA368),
      mist: Color(0xFFF5DCBF),
      darkAccent: Color(0xFF804615),
      darkAccentTop: Color(0xFFA15B20),
      darkAccentBottom: Color(0xFF542C0C),
      darkHighlight: Color(0xFFD48139),
      darkMist: Color(0xFFE8BC90),
    ),
  };

  static AppPaletteSpec? _dynamicSpec;

  static void setDynamicSpec(AppPaletteSpec? spec) {
    _dynamicSpec = spec;
  }

  static AppPaletteSpec of(AppColorPalette palette) {
    if (palette == AppColorPalette.materialYou) {
      return _dynamicSpec ?? _glacier;
    }
    return specs[palette] ?? _glacier;
  }
}

/// Surfaces claires et sombres dynamiquement teintées par la palette active.
final class AppPaletteSurfaces {
  const AppPaletteSurfaces({
    required this.scaffoldLight,
    required this.surfaceSoftBottom,
    required this.surfaceBorderLight,
    required this.pillIdleLight,
    required this.toggleTrackLight,
    required this.surfaceElevatedLightTop,
    required this.surfaceElevatedLightMid,
    required this.surfaceElevatedLightBottom,
    required this.closeButtonLightTop,
    required this.closeButtonLightMid,
    required this.closeButtonLightBottom,
    required this.inputIdleLightTop,
    required this.inputIdleLightBottom,
    required this.inputFocusedLightBottom,
    required this.chipLightTop,
    required this.chipLightBottom,
    required this.darkBackground,
    required this.darkSurface,
    required this.darkSurfaceTop,
    required this.darkSurfaceBottom,
    required this.darkSurfaceElevatedTop,
    required this.darkSurfaceElevatedMid,
    required this.darkSurfaceElevatedBottom,
    required this.darkInputIdleTop,
    required this.darkInputIdleBottom,
    required this.darkInputFocusedTop,
    required this.darkInputFocusedBottom,
    required this.darkPillIdle,
    required this.darkDivider,
    required this.darkToggleTrack,
    required this.darkSecondaryText,
  });

  final Color scaffoldLight;
  final Color surfaceSoftBottom;
  final Color surfaceBorderLight;
  final Color pillIdleLight;
  final Color toggleTrackLight;
  final Color surfaceElevatedLightTop;
  final Color surfaceElevatedLightMid;
  final Color surfaceElevatedLightBottom;
  final Color closeButtonLightTop;
  final Color closeButtonLightMid;
  final Color closeButtonLightBottom;
  final Color inputIdleLightTop;
  final Color inputIdleLightBottom;
  final Color inputFocusedLightBottom;
  final Color chipLightTop;
  final Color chipLightBottom;
  final Color darkBackground;
  final Color darkSurface;
  final Color darkSurfaceTop;
  final Color darkSurfaceBottom;
  final Color darkSurfaceElevatedTop;
  final Color darkSurfaceElevatedMid;
  final Color darkSurfaceElevatedBottom;
  final Color darkInputIdleTop;
  final Color darkInputIdleBottom;
  final Color darkInputFocusedTop;
  final Color darkInputFocusedBottom;
  final Color darkPillIdle;
  final Color darkDivider;
  final Color darkToggleTrack;
  final Color darkSecondaryText;

  static Color _mix(Color base, Color tint, double amount) =>
      Color.lerp(base, tint, amount) ?? base;

  factory AppPaletteSurfaces.fromSpec(AppPaletteSpec spec) {
    return AppPaletteSurfaces(
      scaffoldLight: _mix(const Color(0xFFEDF1F7), spec.mist, 0.42),
      surfaceSoftBottom: _mix(const Color(0xFFF0F2F5), spec.mist, 0.42),
      surfaceBorderLight: _mix(const Color(0xFFDCE1E8), spec.soft, 0.24),
      pillIdleLight: _mix(const Color(0xFFDEE5EE), spec.mist, 0.45),
      toggleTrackLight: _mix(const Color(0xFFC8CED6), spec.soft, 0.30),
      surfaceElevatedLightTop: _mix(const Color(0xFFE8ECF2), spec.mist, 0.44),
      surfaceElevatedLightMid: _mix(const Color(0xFFDFE4EB), spec.mist, 0.50),
      surfaceElevatedLightBottom:
          _mix(const Color(0xFFD4DAE2), spec.soft, 0.28),
      closeButtonLightTop: _mix(const Color(0xFFE3E7ED), spec.mist, 0.48),
      closeButtonLightMid: _mix(const Color(0xFFD8DEE6), spec.mist, 0.52),
      closeButtonLightBottom: _mix(const Color(0xFFCCD3DC), spec.soft, 0.30),
      inputIdleLightTop: _mix(const Color(0xFFE6EAF0), spec.mist, 0.44),
      inputIdleLightBottom: _mix(const Color(0xFFDDE2E9), spec.mist, 0.48),
      inputFocusedLightBottom: _mix(const Color(0xFFEDF0F5), spec.mist, 0.36),
      chipLightTop:
          _mix(const Color(0xFFFFFFFF), spec.mist, 0.14).withAlpha(0xFA),
      chipLightBottom:
          _mix(const Color(0xFFE8ECF2), spec.mist, 0.44).withAlpha(0xF0),
      darkBackground: _mix(const Color(0xFF090B0F), spec.darkAccentBottom, 0.36),
      darkSurface: _mix(const Color(0xFF171B22), spec.darkAccent, 0.30),
      darkSurfaceTop: _mix(const Color(0xFF1D2229), spec.darkAccent, 0.36),
      darkSurfaceBottom:
          _mix(const Color(0xFF12151A), spec.darkAccentBottom, 0.34),
      darkSurfaceElevatedTop:
          _mix(const Color(0xFF282E38), spec.darkAccentTop, 0.38),
      darkSurfaceElevatedMid:
          _mix(const Color(0xFF21262F), spec.darkAccent, 0.36),
      darkSurfaceElevatedBottom:
          _mix(const Color(0xFF191D24), spec.darkAccentBottom, 0.36),
      darkInputIdleTop: _mix(const Color(0xFF252B34), spec.darkAccent, 0.34),
      darkInputIdleBottom:
          _mix(const Color(0xFF1E232B), spec.darkAccentBottom, 0.32),
      darkInputFocusedTop: _mix(const Color(0xFF2A313C), spec.darkAccent, 0.38),
      darkInputFocusedBottom:
          _mix(const Color(0xFF20262F), spec.darkAccentBottom, 0.36),
      darkPillIdle: _mix(const Color(0xFF2D3542), spec.darkAccentTop, 0.42),
      darkDivider: _mix(const Color(0xFF282E38), spec.darkAccent, 0.38),
      darkToggleTrack: _mix(const Color(0xFF2B323D), spec.darkAccent, 0.40),
      darkSecondaryText: _mix(const Color(0xFFA0A5AD), spec.darkMist, 0.34),
    );
  }
}
