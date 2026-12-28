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

/// Journée ciblée pour le pack de données hors-ligne.
enum OfflineDownloadDay { today, tomorrow }

/// Modale de choix de la journée avant d'ouvrir la grille de sélection de zones.
/// L'option « Demain » reste désactivée tant que le BERA n'est pas publié (~16h).
final class OfflineDayPickerDialog extends StatelessWidget {
  const OfflineDayPickerDialog({
    super.key,
    required this.isTomorrowAvailable,
  });

  final bool isTomorrowAvailable;

  /// Le BERA du lendemain est publié généralement vers 16h (heure locale).
  static bool tomorrowBeraAvailable([DateTime? nowLocal]) {
    final now = nowLocal ?? DateTime.now();
    return now.hour >= 16;
  }

  static Future<OfflineDownloadDay?> show(BuildContext context) {
    return CimeBottomSheet.show<OfflineDownloadDay>(
      context,
      builder: (_) => OfflineDayPickerDialog(
        isTomorrowAvailable: tomorrowBeraAvailable(),
      ),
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
                  'Télécharger les données',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: titleColor,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Cartes IGN, satellite, calques, BERA et prévisions neige hors-ligne.',
                style: TextStyle(fontSize: 13, color: mutedColor),
              ),
              const SizedBox(height: 20),
              CimePillButton(
                variant: CimeButtonVariant.primary,
                onPressed: () {
                  CimeHaptics.medium();
                  Navigator.of(context).pop(OfflineDownloadDay.today);
                },
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(Icons.today_rounded, size: 20),
                    SizedBox(width: 10),
                    Text("Aujourd'hui"),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Opacity(
                opacity: isTomorrowAvailable ? 1.0 : 0.45,
                child: CimePillButton(
                  variant: CimeButtonVariant.secondary,
                  onPressed: isTomorrowAvailable
                      ? () {
                          CimeHaptics.selection();
                          Navigator.of(context)
                              .pop(OfflineDownloadDay.tomorrow);
                        }
                      : null,
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(Icons.event_rounded, size: 20),
                      SizedBox(width: 10),
                      Text('Demain'),
                    ],
                  ),
                ),
              ),
              if (!isTomorrowAvailable) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  "Le BERA de demain n'est pas encore sorti (publié généralement vers 16h).",
                  style: TextStyle(fontSize: 12, color: mutedColor),
                ),
              ],
            ],
          ),
        ),
        Positioned(
          top: 14,
          right: 14,
          child: CimeCloseButton(
            onTap: () => Navigator.of(context).pop(),
          ),
        ),
      ],
    );
  }
}
