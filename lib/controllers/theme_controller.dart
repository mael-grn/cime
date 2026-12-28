// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_color_palettes.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/enums/app_color_palette.dart';

/// Contrôleur du thème (clair, sombre ou système par défaut) et de la palette
/// de couleurs d'accentuation de l'application.
final class ThemeController extends ChangeNotifier {
  ThemeMode _themeMode = ThemeMode.system;
  AppColorPalette _colorPalette = AppColorPalette.glacier;

  ThemeMode get themeMode => _themeMode;
  AppColorPalette get colorPalette => _colorPalette;
  bool get isDarkMode => _themeMode == ThemeMode.dark;

  void setThemeMode(ThemeMode mode) {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
  }

  void setColorPalette(AppColorPalette palette) {
    if (_colorPalette == palette) return;
    _colorPalette = palette;
    AppColors.setActivePalette(palette);
    notifyListeners();
  }

  void updateDynamicPalette(AppPaletteSpec? spec) {
    AppColorPalettes.setDynamicSpec(spec);
    if (_colorPalette == AppColorPalette.materialYou) {
      AppColors.setActivePalette(AppColorPalette.materialYou);
      notifyListeners();
    }
  }

  void setDarkMode(bool value) {
    setThemeMode(value ? ThemeMode.dark : ThemeMode.light);
  }

  void toggle() => setDarkMode(!isDarkMode);
}
