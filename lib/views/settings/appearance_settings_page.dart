// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/core/theme/app_color_palettes.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/dialogs/color_palette_picker_dialog.dart';
import 'package:cime/dialogs/theme_picker_dialog.dart';
import 'package:cime/enums/app_color_palette.dart';
import 'package:cime/widgets/generic/cime_grouped_column.dart';
import 'package:cime/widgets/generic/cime_material_you_icon.dart';
import 'package:cime/widgets/generic/cime_sub_page.dart';
import 'package:cime/widgets/form/modern_toggle.dart';

/// Sous-page « Apparence » : thème (Clair / Sombre / Système), palette de
/// couleurs et retours haptiques.
final class AppearanceSettingsPage extends StatelessWidget {
  const AppearanceSettingsPage({super.key});

  static (IconData, String) summaryFor(ThemeMode mode) {
    return switch (mode) {
      ThemeMode.light => (Icons.light_mode_rounded, 'Clair'),
      ThemeMode.dark => (Icons.dark_mode_rounded, 'Sombre'),
      ThemeMode.system => (Icons.brightness_auto_rounded, 'Système'),
    };
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final themeController = scope.themeController;
    final settings = scope.settingsController;

    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[themeController, settings]),
      builder: (context, _) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final primaryText = AppColors.primaryText(isDark);
        final secondaryText = AppColors.secondaryText(isDark);
        final (IconData themeIcon, String themeLabel) =
            summaryFor(themeController.themeMode);
        final palette = themeController.colorPalette;
        final paletteSwatch =
            AppColorPalettes.of(palette).previewColor(isDark);

        return CimeSubPage(
          title: 'Apparence',
          children: <Widget>[
            CimeGroupedColumn(
              children: <Widget>[
                CimeGroupedTapTile(
                  onTap: () {
                    settings.triggerHaptic();
                    ThemePickerDialog.show(
                      context,
                      themeController: themeController,
                    );
                  },
                  child: Row(
                    children: <Widget>[
                      Icon(themeIcon, size: 21, color: primaryText),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          'Thème',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w500,
                            color: primaryText,
                          ),
                        ),
                      ),
                      Text(
                        themeLabel,
                        style: TextStyle(
                          fontSize: 14.5,
                          color: secondaryText,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: secondaryText,
                      ),
                    ],
                  ),
                ),
                CimeGroupedTapTile(
                  onTap: () {
                    settings.triggerHaptic();
                    ColorPalettePickerDialog.show(
                      context,
                      themeController: themeController,
                    );
                  },
                  child: Row(
                    children: <Widget>[
                      if (palette == AppColorPalette.materialYou)
                        CimeMaterialYouIcon(
                          size: 21,
                          borderColor: primaryText.withAlpha(0x28),
                        )
                      else
                        Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: paletteSwatch,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: primaryText.withAlpha(0x28),
                              width: 1.2,
                            ),
                          ),
                        ),
                      const SizedBox(width: 15),
                      Expanded(
                        child: Text(
                          'Couleur',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w500,
                            color: primaryText,
                          ),
                        ),
                      ),
                      Text(
                        palette.label,
                        style: TextStyle(
                          fontSize: 14.5,
                          color: secondaryText,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: secondaryText,
                      ),
                    ],
                  ),
                ),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Retours haptiques',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w500,
                              color: primaryText,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Légères vibrations tactiles lors des interactions dans l\'interface.',
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.35,
                              color: secondaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    ModernToggle(
                      value: settings.hapticsEnabled,
                      onChanged: settings.setHapticsEnabled,
                    ),
                  ],
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
