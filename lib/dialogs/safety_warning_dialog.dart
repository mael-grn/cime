// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/core/theme/app_typography.dart';
import 'package:cime/dialogs/cime_bottom_sheet.dart';
import 'package:cime/widgets/generic/cime_pill_button.dart';

/// Clause de sécurité montagne obligatoire (GEMINI.md).
final class SafetyWarningDialog extends StatelessWidget {
  const SafetyWarningDialog({super.key});

  static Future<void> show(BuildContext context) {
    return CimeBottomSheet.show<void>(
      context,
      builder: (_) => const SafetyWarningDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = isDark ? AppColors.snowWhite : AppColors.inkBlack;

    return Padding(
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
            Text(
              'Rappel de sécurité',
              style: AppTypography.sectionTitle.copyWith(color: primaryText),
            ),
            const SizedBox(height: 16),
            Text(
              'Les cartes de pentes et traces hivernales sont des aides à la '
              'décision, jamais une garantie de sécurité.\n\n'
              'Consultez systématiquement le BERA, emportez le matériel '
              'adapté (DVA, pelle, sonde) et évaluez les conditions réelles '
              'sur le terrain.',
              style: TextStyle(
                fontSize: 14,
                height: 1.5,
                color: primaryText,
              ),
            ),
            const SizedBox(height: 24),
            CimePillButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('COMPRIS'),
            ),
          ],
        ),
    );
  }
}
