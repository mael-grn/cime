import 'package:material_ui/material_ui.dart';

/// Palette officielle CIME inspirée de DESIGN.md.
/// 100 % Flat : la hiérarchie repose uniquement sur le contraste et le verre dépoli.
abstract final class AppColors {
  // Surfaces & Bases
  static const Color obsidianBlack = Color(0xFF070B12);
  static const Color pureWhite = Color(0xFFFFFFFF);
  static const Color snowWhite = Color(0xFFF6F9FD);
  static const Color surfaceFrostedLight = Color(0xCCFFFFFF);
  static const Color surfaceFrostedCard = Color(0xD9FFFFFF);
  static const Color surfaceDarkTranslucent = Color(0x1FFFFFFF);
  static const Color iconContainerLight = Color(0xFFF3F5F8);

  // Dégradé Frosted Mesh
  static const Color deepMidnightBlue = Color(0xFF0C1E3E);
  static const Color electricCobalt = Color(0xFF1D4E9E);
  static const Color glacierBlue = Color(0xFF6B9AC4);
  static const Color iceMistBlue = Color(0xFFD6E6F2);

  // Typographie & Sémantique
  static const Color inkBlack = Color(0xFF0A0D14);
  static const Color neutralGray = Color(0xFF7A828F);
  static const Color positiveGreen = Color(0xFF16A34A);

  // Seuils de pentes IGN (30°, 35°, 40°, 45°)
  static const Color slope30 = Color(0xFFFACC15);
  static const Color slope35 = Color(0xFFF97316);
  static const Color slope40 = Color(0xFFEF4444);
  static const Color slope45 = Color(0xFFA855F7);

  static const LinearGradient frostedMeshGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[
      obsidianBlack,
      deepMidnightBlue,
      electricCobalt,
      iceMistBlue,
    ],
    stops: <double>[0.0, 0.35, 0.72, 1.0],
  );
}
