// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/dialogs/cime_bottom_sheet.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/widgets/generic/cime_close_button.dart';
import 'package:cime/widgets/generic/cime_pill_button.dart';

/// Demande confirmation avant d'interrompre un téléchargement hors-ligne en cours.
final class CancelDownloadDialog extends StatelessWidget {
  const CancelDownloadDialog({super.key});

  static Future<bool> show(BuildContext context) async {
    final result = await CimeBottomSheet.show<bool>(
      context,
      builder: (_) => const CancelDownloadDialog(),
    );
    return result == true;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = AppColors.primaryText(isDark);
    final mutedColor = AppColors.secondaryText(isDark);

    return Stack(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(right: 46),
                child: Text(
                  'Annuler le téléchargement ?',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: titleColor,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                "Tout ce qui a été téléchargé jusqu'à présent pour cette sortie sera supprimé.",
                style: TextStyle(fontSize: 13.5, color: mutedColor),
              ),
              const SizedBox(height: 20),
              CimePillButton(
                variant: CimeButtonVariant.primary,
                onPressed: () {
                  CimeHaptics.selection();
                  Navigator.of(context).pop(false);
                },
                child: const Text('Continuer'),
              ),
              const SizedBox(height: 10),
              CimePillButton(
                variant: CimeButtonVariant.danger,
                onPressed: () {
                  CimeHaptics.medium();
                  Navigator.of(context).pop(true);
                },
                child: const Text('Annuler le téléchargement'),
              ),
            ],
          ),
        ),
        Positioned(
          top: 14,
          right: 14,
          child: CimeCloseButton(
            onTap: () => Navigator.of(context).pop(false),
          ),
        ),
      ],
    );
  }
}
