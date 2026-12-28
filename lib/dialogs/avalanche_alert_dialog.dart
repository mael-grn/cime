// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/track_controller.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/core/theme/app_typography.dart';
import 'package:cime/dialogs/cime_bottom_sheet.dart';
import 'package:cime/models/avalanche_alert_event.dart';
import 'package:cime/widgets/generic/cime_close_button.dart';
import 'package:cime/widgets/generic/cime_pill_button.dart';
import 'package:cime/widgets/specific/risk/bera_risk_icon.dart';

/// Popup modale minimaliste d'alerte avalanche : titre, niveau de risque réel,
/// bouton « ARRÊTER ». Se ferme automatiquement si l'alerte est arrêtée depuis
/// la notification système.
final class AvalancheAlertDialog extends StatefulWidget {
  const AvalancheAlertDialog({
    super.key,
    required this.event,
    required this.trackController,
  });

  final AvalancheAlertEvent event;
  final TrackController trackController;

  static Future<void> show(
    BuildContext context, {
    required AvalancheAlertEvent event,
    required TrackController trackController,
  }) async {
    await CimeBottomSheet.show<void>(
      context,
      builder: (_) => AvalancheAlertDialog(
        event: event,
        trackController: trackController,
      ),
    );
    trackController.dismissAvalancheAlert();
  }

  @override
  State<AvalancheAlertDialog> createState() => _AvalancheAlertDialogState();
}

final class _AvalancheAlertDialogState extends State<AvalancheAlertDialog> {
  @override
  void initState() {
    super.initState();
    widget.trackController.addListener(_onControllerChanged);
  }

  @override
  void dispose() {
    widget.trackController.removeListener(_onControllerChanged);
    super.dispose();
  }

  void _onControllerChanged() {
    if (!mounted) return;
    if (widget.trackController.activeAvalancheAlert == null) {
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);
    final secondaryText = AppColors.secondaryText(isDark);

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
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              const SizedBox(height: 12),
              BeraRiskIcon(
                riskScale: widget.event.estimatedScale,
                size: 84,
              ),
              const SizedBox(height: 20),
              Text(
                widget.event.title,
                textAlign: TextAlign.center,
                style: AppTypography.sectionTitle.copyWith(
                  fontWeight: FontWeight.w700,
                  color: primaryText,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                widget.event.riskLabel,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: secondaryText,
                ),
              ),
              const SizedBox(height: 26),
              CimePillButton(
                variant: CimeButtonVariant.secondary,
                height: 52,
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('ARRÊTER'),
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
