import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/core/theme/app_typography.dart';
import 'package:cime/dialogs/cime_bottom_sheet.dart';
import 'package:cime/models/avalanche_alert_event.dart';
import 'package:cime/widgets/generic/cime_close_button.dart';
import 'package:cime/widgets/generic/cime_pill_button.dart';

/// Popup modale d'alerte avalanche affichée dans l'application lors de l'entrée
/// en zone de risque estimé 4/5 (Fort) ou 5/5 (Extrême).
/// Conforme à DESIGN.md : minimaliste, zéro ombre, texte strictement neutre.
final class AvalancheAlertDialog extends StatelessWidget {
  const AvalancheAlertDialog({
    super.key,
    required this.event,
    required this.onStop,
  });

  final AvalancheAlertEvent event;
  final VoidCallback onStop;

  static Future<void> show(
    BuildContext context, {
    required AvalancheAlertEvent event,
    required VoidCallback onStop,
  }) async {
    await CimeBottomSheet.show<void>(
      context,
      builder: (_) => AvalancheAlertDialog(
        event: event,
        onStop: onStop,
      ),
    );
    onStop();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);
    final secondaryText = AppColors.secondaryText(isDark);
    final badgeColor = event.isExtreme ? AppColors.slope45 : AppColors.slope40;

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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(right: 48),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: badgeColor,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.warning_rounded,
                        color: AppColors.snowWhite,
                        size: 19,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        event.title,
                        style: AppTypography.sectionTitle.copyWith(
                          color: primaryText,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                event.metricsSummary,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: secondaryText,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                event.alertMessage,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.5,
                  color: primaryText,
                ),
              ),
              const SizedBox(height: 24),
              CimePillButton(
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
