// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/settings_controller.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/dialogs/cime_bottom_sheet.dart';
import 'package:cime/services/bug_report_service.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/widgets/generic/cime_pill_button.dart';
import 'package:cime/widgets/generic/cime_toast.dart';
import 'package:cime/widgets/generic/deep_blue_relief.dart';

/// Popup ouverte lorsque l'utilisateur secoue le téléphone pour proposer
/// l'envoi d'un rapport de bug, avec case à cocher à effet instantané pour
/// désactiver la détection de secousse.
final class BugReportDialog extends StatelessWidget {
  const BugReportDialog({
    super.key,
    required this.settingsController,
  });

  final SettingsController settingsController;

  static Future<void> show(
    BuildContext context, {
    required SettingsController settingsController,
  }) {
    return CimeBottomSheet.show<void>(
      context,
      barrierDismissible: true,
      builder: (_) => BugReportDialog(settingsController: settingsController),
    );
  }

  Future<void> _openReport(BuildContext context) async {
    CimeHaptics.light();
    Navigator.of(context).pop();
    final opened = await BugReportService.instance.openBugReportPage();
    if (!opened && context.mounted) {
      await Clipboard.setData(
        const ClipboardData(text: BugReportService.newIssueUrl),
      );
      if (context.mounted) {
        CimeToast.show(context, 'Lien du rapport copié');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);
    final secondaryText = AppColors.secondaryText(isDark);
    final accent = DeepBlueRelief.colorFor(isDark);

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
            Icons.bug_report_outlined,
            size: 28,
            color: primaryText,
          ),
          const SizedBox(height: 10),
          Text(
            'Signaler un bug',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: primaryText,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Tu as repéré un problème ? Ouvre un rapport de bug sur GitHub pour aider à améliorer Cime.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.4,
              color: secondaryText,
            ),
          ),
          const SizedBox(height: 18),
          ListenableBuilder(
            listenable: settingsController,
            builder: (context, _) {
              final disableChecked = !settingsController.shakeToReportEnabled;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  CimeHaptics.light();
                  settingsController.setShakeToReportEnabled(disableChecked);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        curve: Curves.easeOutCubic,
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          color: disableChecked
                              ? accent
                              : (isDark
                                  ? AppColors.darkPillIdle
                                  : AppColors.pillIdleLight),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: disableChecked
                            ? const Icon(
                                Icons.check_rounded,
                                size: 15,
                                color: AppColors.pureWhite,
                              )
                            : null,
                      ),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          'Désactiver « Secouer pour signaler »',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            color: primaryText,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 20),
          Row(
            children: <Widget>[
              Expanded(
                child: CimePillButton(
                  variant: CimeButtonVariant.secondary,
                  height: 50,
                  onPressed: () {
                    CimeHaptics.light();
                    Navigator.of(context).pop();
                  },
                  child: const Text('Annuler'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: CimePillButton(
                  variant: CimeButtonVariant.primary,
                  height: 50,
                  onPressed: () => _openReport(context),
                  child: const Text('Signaler'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
