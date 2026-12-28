// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/theme_controller.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/dialogs/cime_bottom_sheet.dart';
import 'package:cime/widgets/generic/cime_close_button.dart';
import 'package:cime/widgets/generic/cime_pill_button.dart';
import 'package:cime/widgets/generic/theme_reveal_overlay.dart';

/// Popup de choix du thème (Clair, Sombre, Suivre le système).
/// Tous les boutons sont secondaires sauf celui sélectionné (`CimeWaveToggleButton`).
/// Cliquer sur un autre vide l'ancien, remplit le nouveau et lance la transition
/// depuis le bas de l'écran sans fermer la popup. Cliquer sur l'actif ne fait rien.
final class ThemePickerDialog extends StatefulWidget {
  const ThemePickerDialog({
    super.key,
    required this.themeController,
  });

  final ThemeController themeController;

  static Future<void> show(
    BuildContext context, {
    required ThemeController themeController,
  }) {
    return CimeBottomSheet.show<void>(
      context,
      builder: (_) => ThemePickerDialog(themeController: themeController),
    );
  }

  @override
  State<ThemePickerDialog> createState() => _ThemePickerDialogState();
}

final class _ThemePickerDialogState extends State<ThemePickerDialog> {
  static const List<(ThemeMode, String, IconData)> _options =
      <(ThemeMode, String, IconData)>[
    (ThemeMode.light, 'Clair', Icons.light_mode_rounded),
    (ThemeMode.dark, 'Sombre', Icons.dark_mode_rounded),
    (ThemeMode.system, 'Suivre le système', Icons.brightness_auto_rounded),
  ];

  late ThemeMode _selectedMode;

  @override
  void initState() {
    super.initState();
    _selectedMode = widget.themeController.themeMode;
  }

  void _selectMode(ThemeMode mode) {
    if (mode == _selectedMode) return;
    setState(() => _selectedMode = mode);
    widget.themeController.setThemeMode(mode);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = AppColors.primaryText(isDark);

    return Stack(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppDimensions.screenMargin,
            22,
            AppDimensions.screenMargin,
            22,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(right: 48),
                child: Text(
                  'Thème',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                    color: titleColor,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              for (var i = 0; i < _options.length; i++) ...<Widget>[
                CimePillButton(
                  variant: _selectedMode == _options[i].$1
                      ? CimeButtonVariant.primary
                      : CimeButtonVariant.secondary,
                  restBorderRadius:
                      _selectedMode == _options[i].$1 ? 14.0 : null,
                  onPressed: () => _selectMode(_options[i].$1),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(_options[i].$3, size: 19),
                      const SizedBox(width: 9),
                      Text(_options[i].$2),
                    ],
                  ),
                ),
                if (i < _options.length - 1) const SizedBox(height: 10),
              ],
            ],
          ),
        ),
        Positioned(
          top: CimeCloseButton.cornerInset,
          right: CimeCloseButton.cornerInset,
          child: CimeCloseButton(
            onTap: () => Navigator.of(context).pop(),
          ),
        ),
      ],
    );
  }
}
