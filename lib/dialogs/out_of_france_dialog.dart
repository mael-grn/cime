// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/dialogs/cime_bottom_sheet.dart';
import 'package:cime/widgets/generic/cime_pill_button.dart';
import 'package:cime/utils/cime_haptics.dart';

/// Popup minimaliste affichée lorsque la carte ou la position sort des limites
/// de la France, proposant de revenir sur la position par défaut (Chamonix).
final class OutOfFranceDialog extends StatelessWidget {
  const OutOfFranceDialog({super.key});

  static Future<bool> show(BuildContext context) async {
    final shouldReturn = await CimeBottomSheet.show<bool>(
      context,
      barrierDismissible: true,
      builder: (_) => const OutOfFranceDialog(),
    );
    return shouldReturn ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = AppColors.primaryText(isDark);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppDimensions.screenMargin,
        22,
        AppDimensions.screenMargin,
        22,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.darkDivider
                  : AppColors.iconContainerLight,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              Icons.public_off_rounded,
              size: 24,
              color: titleColor,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Hors des limites',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: titleColor,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Les cartes IGN couvrent uniquement la France.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: AppColors.neutralGray,
            ),
          ),
          const SizedBox(height: 22),
          CimePillButton(
            onPressed: () {
              CimeHaptics.selection();
              Navigator.of(context).pop(true);
            },
            child: const Text('Revenir en France'),
          ),
        ],
      ),
    );
  }
}
