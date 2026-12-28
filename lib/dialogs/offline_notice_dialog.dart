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

/// Popup affichée lorsqu'une action nécessite du réseau hors connexion sur une
/// zone non téléchargée pour une sortie hors-ligne.
final class OfflineNoticeDialog extends StatelessWidget {
  const OfflineNoticeDialog({super.key});

  static Future<void> show(BuildContext context) {
    return CimeBottomSheet.show<void>(
      context,
      builder: (_) => const OfflineNoticeDialog(),
    );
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
                  'Hors connexion',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: titleColor,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                "Vous êtes hors connexion et cette zone n'a pas été téléchargée pour une sortie hors ligne.",
                style: TextStyle(fontSize: 13.5, color: mutedColor),
              ),
              const SizedBox(height: 20),
              CimePillButton(
                variant: CimeButtonVariant.primary,
                onPressed: () {
                  CimeHaptics.selection();
                  Navigator.of(context).pop();
                },
                child: const Text('Compris'),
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
