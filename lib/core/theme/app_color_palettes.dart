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
    deep: Color(0xFF2F5C7E),
    deepTop: Color(0xFF487CA3),
    deepBottom: Color(0xFF224560),
    cobalt: Color(0xFF447EA6),
    cobaltTop: Color(0xFF5E9AC2),
    cobaltBottom: Color(0xFF316285),
    soft: Color(0xFF7BA8C7),
    mist: Color(0xFFCFE4F2),
    darkAccent: Color(0xFF2B4662),
    darkAccentTop: Color(0xFF3A5B7C),
    darkAccentBottom: Color(0xFF1D3248),
    darkHighlight: Color(0xFF5A80A6),
    darkMist: Color(0xFF9FBBD4),
  );

  static const Map<AppColorPalette, AppPaletteSpec> specs =
      <AppColorPalette, AppPaletteSpec>{
    AppColorPalette.glacier: _glacier,
    AppColorPalette.granit: AppPaletteSpec(
      deep: Color(0xFF5E5248),
      deepTop: Color(0xFF7A6B5F),
      deepBottom: Color(0xFF453C34),
      cobalt: Color(0xFF78695C),
      cobaltTop: Color(0xFF948375),
      cobaltBottom: Color(0xFF5C4F45),
      soft: Color(0xFFA6988B),
      mist: Color(0xFFE3DDD7),
      darkAccent: Color(0xFF4D423A),
      darkAccentTop: Color(0xFF63564C),
      darkAccentBottom: Color(0xFF362E28),
      darkHighlight: Color(0xFF8C7B6E),
      darkMist: Color(0xFFC9BDB3),
    ),
    AppColorPalette.sauge: AppPaletteSpec(
      deep: Color(0xFF3F665E),
      deepTop: Color(0xFF57857B),
      deepBottom: Color(0xFF2D4B45),
      cobalt: Color(0xFF54857A),
      cobaltTop: Color(0xFF6FA196),
      cobaltBottom: Color(0xFF3E6960),
      soft: Color(0xFF8AB0A7),
      mist: Color(0xFFD4E6E1),
      darkAccent: Color(0xFF31524B),
      darkAccentTop: Color(0xFF416B62),
      darkAccentBottom: Color(0xFF213A35),
      darkHighlight: Color(0xFF65948A),
      darkMist: Color(0xFFA7C9C2),
    ),
    AppColorPalette.alpenglow: AppPaletteSpec(
      deep: Color(0xFF8C4155),
      deepTop: Color(0xFFAD576E),
      deepBottom: Color(0xFF692E3E),
      cobalt: Color(0xFFA8546B),
      cobaltTop: Color(0xFFC46E85),
      cobaltBottom: Color(0xFF853E51),
      soft: Color(0xFFC98597),
      mist: Color(0xFFF0D5DC),
      darkAccent: Color(0xFF6E3344),
      darkAccentTop: Color(0xFF8A4256),
      darkAccentBottom: Color(0xFF4F2330),
      darkHighlight: Color(0xFFB36278),
      darkMist: Color(0xFFDCA6B5),
    ),
    AppColorPalette.ocre: AppPaletteSpec(
      deep: Color(0xFF8C5A2B),
      deepTop: Color(0xFFAD743E),
      deepBottom: Color(0xFF69421D),
      cobalt: Color(0xFFA8703B),
      cobaltTop: Color(0xFFC48B54),
      cobaltBottom: Color(0xFF855529),
      soft: Color(0xFFC79B70),
      mist: Color(0xFFF0DFCE),
      darkAccent: Color(0xFF6B4522),
      darkAccentTop: Color(0xFF87582C),
      darkAccentBottom: Color(0xFF4D3016),
      darkHighlight: Color(0xFFB37D49),
      darkMist: Color(0xFFDCB996),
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
      scaffoldLight: _mix(const Color(0xFFFAFAFA), spec.mist, 0.26),
      surfaceSoftBottom: _mix(const Color(0xFFF5F5F5), spec.mist, 0.34),
      surfaceBorderLight: _mix(const Color(0xFFE8E8E8), spec.soft, 0.18),
      pillIdleLight: _mix(const Color(0xFFEEEEEE), spec.mist, 0.42),
      toggleTrackLight: _mix(const Color(0xFFD0D0D0), spec.soft, 0.26),
      surfaceElevatedLightTop: _mix(const Color(0xFFF3F3F3), spec.mist, 0.36),
      surfaceElevatedLightMid: _mix(const Color(0xFFE8E8E8), spec.mist, 0.44),
      surfaceElevatedLightBottom:
          _mix(const Color(0xFFDDDDDD), spec.soft, 0.22),
      closeButtonLightTop: _mix(const Color(0xFFEDEDED), spec.mist, 0.36),
      closeButtonLightMid: _mix(const Color(0xFFDFDFDF), spec.mist, 0.44),
      closeButtonLightBottom: _mix(const Color(0xFFD2D2D2), spec.soft, 0.24),
      inputIdleLightTop: _mix(const Color(0xFFF7F7F7), spec.mist, 0.28),
      inputIdleLightBottom: _mix(const Color(0xFFEFEFEF), spec.mist, 0.38),
      inputFocusedLightBottom: _mix(const Color(0xFFF4F4F4), spec.mist, 0.32),
      chipLightTop:
          _mix(const Color(0xFFFFFFFF), spec.mist, 0.14).withAlpha(0xFA),
      chipLightBottom:
          _mix(const Color(0xFFF2F2F2), spec.mist, 0.38).withAlpha(0xF0),
      darkBackground: _mix(const Color(0xFF08090B), spec.darkAccentBottom, 0.22),
      darkSurface: _mix(const Color(0xFF131416), spec.darkAccent, 0.24),
      darkSurfaceTop: _mix(const Color(0xFF191B1E), spec.darkAccent, 0.28),
      darkSurfaceBottom:
          _mix(const Color(0xFF0F1012), spec.darkAccentBottom, 0.24),
      darkSurfaceElevatedTop:
          _mix(const Color(0xFF26282C), spec.darkAccentTop, 0.28),
      darkSurfaceElevatedMid:
          _mix(const Color(0xFF1E2024), spec.darkAccent, 0.28),
      darkSurfaceElevatedBottom:
          _mix(const Color(0xFF16181B), spec.darkAccentBottom, 0.28),
      darkInputIdleTop: _mix(const Color(0xFF16181B), spec.darkAccent, 0.22),
      darkInputIdleBottom:
          _mix(const Color(0xFF101214), spec.darkAccentBottom, 0.22),
      darkInputFocusedTop: _mix(const Color(0xFF1F2226), spec.darkAccent, 0.28),
      darkInputFocusedBottom:
          _mix(const Color(0xFF16191D), spec.darkAccentBottom, 0.26),
      darkPillIdle: _mix(const Color(0xFF17191C), spec.darkAccent, 0.24),
      darkDivider: _mix(const Color(0xFF212428), spec.darkAccent, 0.30),
      darkToggleTrack: _mix(const Color(0xFF262A2F), spec.darkAccent, 0.32),
      darkSecondaryText: _mix(const Color(0xFF9EA0A4), spec.darkMist, 0.32),
    );
  }
}
