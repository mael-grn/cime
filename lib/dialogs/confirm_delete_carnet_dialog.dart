// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_typography.dart';
import 'package:cime/dialogs/cime_bottom_sheet.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/widgets/generic/cime_close_button.dart';
import 'package:cime/widgets/generic/cime_pill_button.dart';

/// Popup de confirmation avant suppression d'un ou plusieurs dossiers / éléments du Carnet.
final class ConfirmDeleteCarnetDialog extends StatelessWidget {
  const ConfirmDeleteCarnetDialog({
    super.key,
    required this.folderCount,
    required this.trackCount,
  });

  final int folderCount;
  final int trackCount;

  static Future<bool> show(
    BuildContext context, {
    required int folderCount,
    required int trackCount,
  }) async {
    final confirmed = await CimeBottomSheet.show<bool>(
      context,
      builder: (_) => ConfirmDeleteCarnetDialog(
        folderCount: folderCount,
        trackCount: trackCount,
      ),
    );
    return confirmed ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);
    final secondaryText = AppColors.secondaryText(isDark);

    final title = folderCount > 0
        ? (folderCount == 1
            ? 'Supprimer le dossier ?'
            : 'Supprimer $folderCount dossiers ?')
        : (trackCount == 1
            ? 'Supprimer cet élément ?'
            : 'Supprimer $trackCount éléments ?');

    final message = folderCount > 0
        ? 'Cette action supprimera définitivement '
            '${folderCount == 1 ? 'ce dossier' : 'ces dossiers'} ainsi que '
            'tous les GPX, activités et points '
            '${trackCount > 0 ? '($trackCount au total) ' : ''}qu\'${folderCount == 1 ? 'il contient' : 'ils contiennent'}.'
        : 'Cette action est définitive et supprimera la sélection du Carnet.';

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
                  title,
                  style: AppTypography.sectionTitle.copyWith(
                    color: primaryText,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                message,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.4,
                  color: secondaryText,
                ),
              ),
              const SizedBox(height: 22),
              CimePillButton(
                variant: CimeButtonVariant.danger,
                onPressed: () {
                  CimeHaptics.medium();
                  Navigator.of(context).pop<bool>(true);
                },
                child: const Text('Supprimer'),
              ),
              const SizedBox(height: 10),
              CimePillButton(
                variant: CimeButtonVariant.secondary,
                onPressed: () => Navigator.of(context).pop<bool>(false),
                child: const Text('Annuler'),
              ),
            ],
          ),
        ),
        Positioned(
          top: CimeCloseButton.cornerInset,
          right: CimeCloseButton.cornerInset,
          child: CimeCloseButton(
            onTap: () => Navigator.of(context).pop<bool>(false),
          ),
        ),
      ],
    );
  }
}
