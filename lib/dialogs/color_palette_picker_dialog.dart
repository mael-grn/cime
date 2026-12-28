// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/theme_controller.dart';
import 'package:cime/core/theme/app_color_palettes.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/dialogs/cime_bottom_sheet.dart';
import 'package:cime/enums/app_color_palette.dart';
import 'package:cime/services/dynamic_color_service.dart';
import 'package:cime/widgets/generic/cime_close_button.dart';
import 'package:cime/widgets/generic/cime_material_you_icon.dart';
import 'package:cime/widgets/generic/cime_pill_button.dart';
import 'package:cime/widgets/generic/theme_reveal_overlay.dart';

/// Popup de choix de la palette d'accentuation (Glacier, Granit, Sauge,
/// Alpenglow, Ocre). Même principe que `ThemePickerDialog` : boutons
/// `CimeWaveToggleButton` avec transition depuis le bas sans fermeture auto.
final class ColorPalettePickerDialog extends StatefulWidget {
  const ColorPalettePickerDialog({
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
      builder: (_) =>
          ColorPalettePickerDialog(themeController: themeController),
    );
  }

  @override
  State<ColorPalettePickerDialog> createState() =>
      _ColorPalettePickerDialogState();
}

final class _ColorPalettePickerDialogState
    extends State<ColorPalettePickerDialog> {
  late AppColorPalette _selectedPalette;

  @override
  void initState() {
    super.initState();
    _selectedPalette = widget.themeController.colorPalette;
    const DynamicColorService().loadSystemPalette().then((spec) {
      if (!mounted || spec == null) return;
      widget.themeController.updateDynamicPalette(spec);
      setState(() {});
    });
  }

  void _selectPalette(AppColorPalette palette) {
    if (palette == _selectedPalette) return;
    setState(() => _selectedPalette = palette);
    widget.themeController.setColorPalette(palette);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = AppColors.primaryText(isDark);
    final dividerColor = isDark
        ? AppColors.pureWhite.withAlpha(0x18)
        : AppColors.deepMidnightBlue.withAlpha(0x16);
    const fixedPalettes = <AppColorPalette>[
      AppColorPalette.glacier,
      AppColorPalette.granit,
      AppColorPalette.sauge,
      AppColorPalette.alpenglow,
      AppColorPalette.ocre,
    ];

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
                  'Couleur',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                    color: titleColor,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              for (var i = 0; i < fixedPalettes.length; i++) ...<Widget>[
                _PaletteOptionButton(
                  palette: fixedPalettes[i],
                  isActive: _selectedPalette == fixedPalettes[i],
                  isDark: isDark,
                  onTap: () => _selectPalette(fixedPalettes[i]),
                ),
                if (i < fixedPalettes.length - 1) const SizedBox(height: 10),
              ],
              Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 14,
                  horizontal: 10,
                ),
                child: Container(height: 1, color: dividerColor),
              ),
              _PaletteOptionButton(
                palette: AppColorPalette.materialYou,
                isActive: _selectedPalette == AppColorPalette.materialYou,
                isDark: isDark,
                onTap: () => _selectPalette(AppColorPalette.materialYou),
              ),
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

final class _PaletteOptionButton extends StatelessWidget {
  const _PaletteOptionButton({
    required this.palette,
    required this.isActive,
    required this.isDark,
    required this.onTap,
  });

  final AppColorPalette palette;
  final bool isActive;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final swatch = AppColorPalettes.of(palette).previewColor(isDark);
    final borderColor = isActive
        ? AppColors.pureWhite.withAlpha(0xCC)
        : AppColors.primaryText(isDark).withAlpha(0x38);

    return CimePillButton(
      variant:
          isActive ? CimeButtonVariant.primary : CimeButtonVariant.secondary,
      restBorderRadius: isActive ? 14.0 : null,
      onPressed: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (palette == AppColorPalette.materialYou)
            CimeMaterialYouIcon(
              size: 19,
              borderColor: borderColor,
            )
          else
            Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                color: swatch,
                shape: BoxShape.circle,
                border: Border.all(
                  color: borderColor,
                  width: 1.5,
                ),
              ),
            ),
          const SizedBox(width: 10),
          Text(palette.label),
        ],
      ),
    );
  }
}
