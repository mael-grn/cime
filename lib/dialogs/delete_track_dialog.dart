// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/dialogs/cime_bottom_sheet.dart';
import 'package:cime/models/track.dart';
import 'package:cime/widgets/generic/cime_pill_button.dart';
import 'package:cime/utils/cime_haptics.dart';

/// Popup ancrée en bas demandant confirmation avant de supprimer une activité
/// ou une trace GPX. Retourne `true` si l'utilisateur confirme la suppression.
final class DeleteTrackDialog extends StatelessWidget {
  const DeleteTrackDialog({
    super.key,
    required this.track,
  });

  final Track track;

  static Future<bool> show(
    BuildContext context, {
    required Track track,
  }) async {
    final confirmed = await CimeBottomSheet.show<bool>(
      context,
      barrierDismissible: true,
      builder: (_) => DeleteTrackDialog(track: track),
    );
    return confirmed ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final label = track.massif.isNotEmpty ? track.massif : track.name;
    final title = track.isPoint
        ? 'Supprimer ce point ?'
        : track.isActivity
            ? 'Supprimer cette activité ?'
            : 'Supprimer cette trace ?';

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
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppColors.primaryText(isDark),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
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
                  variant: CimeButtonVariant.danger,
                  height: 50,
                  onPressed: () {
                    CimeHaptics.medium();
                    Navigator.of(context).pop(true);
                  },
                  child: const Text('Supprimer'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
