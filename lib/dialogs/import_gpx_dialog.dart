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

/// Popup ancrée en bas informant l'utilisateur qu'il va sélectionner un fichier
/// GPX depuis son appareil avant d'ouvrir le sélecteur de fichiers.
final class ImportGpxDialog extends StatelessWidget {
  const ImportGpxDialog({super.key});

  static Future<bool> show(BuildContext context) async {
    final confirmed = await CimeBottomSheet.show<bool>(
      context,
      barrierDismissible: true,
      builder: (_) => const ImportGpxDialog(),
    );
    return confirmed ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = AppColors.primaryText(isDark);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppDimensions.screenMargin,
        20,
        AppDimensions.screenMargin,
        20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            Icons.upload_file_rounded,
            size: 28,
            color: titleColor,
          ),
          const SizedBox(height: 10),
          Text(
            'Importer un GPX',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: titleColor,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Tu vas devoir sélectionner un fichier .gpx depuis ton appareil pour l’ajouter à tes traces.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.4,
              color: AppColors.neutralGray,
            ),
          ),
          const SizedBox(height: 22),
          Row(
            children: <Widget>[
              Expanded(
                child: CimePillButton(
                  variant: CimeButtonVariant.secondary,
                  height: 50,
                  onPressed: () {
                    CimeHaptics.selection();
                    Navigator.of(context).pop(false);
                  },
                  child: const Text('Annuler'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: CimePillButton(
                  variant: CimeButtonVariant.primary,
                  height: 50,
                  onPressed: () {
                    CimeHaptics.medium();
                    Navigator.of(context).pop(true);
                  },
                  child: const Text('Sélectionner'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
