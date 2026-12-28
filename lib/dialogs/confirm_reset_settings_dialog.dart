// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/core/theme/app_typography.dart';
import 'package:cime/dialogs/cime_bottom_sheet.dart';
import 'package:cime/widgets/generic/cime_close_button.dart';
import 'package:cime/widgets/generic/cime_pill_button.dart';

/// Popup de confirmation avant la réinitialisation de tous les réglages.
final class ConfirmResetSettingsDialog extends StatelessWidget {
  const ConfirmResetSettingsDialog({super.key});

  static Future<bool> show(BuildContext context) async {
    final result = await CimeBottomSheet.show<bool>(
      context,
      builder: (_) => const ConfirmResetSettingsDialog(),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);

    return Stack(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppDimensions.screenMargin,
            24,
            AppDimensions.screenMargin,
            24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(right: 48),
                child: Text(
                  'Réinitialiser les réglages ?',
                  style: AppTypography.sectionTitle.copyWith(
                    color: primaryText,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Toutes les préférences (thème, couleur, unités, carte, GPS et '
                'cache) retrouveront leurs valeurs par défaut. Vos traces et '
                'cartes hors-ligne sont conservées.',
                style: TextStyle(
                  fontSize: 14,
                  height: 1.5,
                  color: primaryText,
                ),
              ),
              const SizedBox(height: 22),
              Row(
                children: <Widget>[
                  Expanded(
                    child: CimePillButton(
                      variant: CimeButtonVariant.secondary,
                      height: 48,
                      onPressed: () => Navigator.of(context).pop(false),
                      child: const Text('Annuler'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: CimePillButton(
                      variant: CimeButtonVariant.danger,
                      height: 48,
                      onPressed: () => Navigator.of(context).pop(true),
                      child: const Text('Réinitialiser'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Positioned(
          top: CimeCloseButton.cornerInset,
          right: CimeCloseButton.cornerInset,
          child: CimeCloseButton(
            onTap: () => Navigator.of(context).pop(false),
          ),
        ),
      ],
    );
  }
}
