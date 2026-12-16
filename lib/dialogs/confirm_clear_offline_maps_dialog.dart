import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/core/theme/app_typography.dart';
import 'package:cime/dialogs/cime_bottom_sheet.dart';
import 'package:cime/utils/geo_utils.dart';
import 'package:cime/widgets/cime_close_button.dart';
import 'package:cime/widgets/cime_pill_button.dart';

/// Popup de confirmation avant la suppression des cartes hors-ligne téléchargées.
final class ConfirmClearOfflineMapsDialog extends StatelessWidget {
  const ConfirmClearOfflineMapsDialog({
    super.key,
    required this.downloadedBytes,
  });

  final int downloadedBytes;

  static Future<bool> show(
    BuildContext context, {
    required int downloadedBytes,
  }) async {
    final result = await CimeBottomSheet.show<bool>(
      context,
      builder: (_) => ConfirmClearOfflineMapsDialog(
        downloadedBytes: downloadedBytes,
      ),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);
    final sizeLabel = GeoUtils.formatBytes(downloadedBytes);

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
                child: Text(
                  'Supprimer les cartes hors-ligne ?',
                  style: AppTypography.sectionTitle.copyWith(
                    color: primaryText,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Toutes les zones téléchargées ($sizeLabel) seront effacées '
                'de cet appareil. Vous devrez les retélécharger pour les '
                'consulter sans réseau.',
                style: TextStyle(
                  fontSize: 14,
                  height: 1.5,
                  color: primaryText,
                ),
              ),
              const SizedBox(height: 22),
              Row(
                children: <Widget>[
                  Expanded(
                    child: CimePillButton(
                      variant: CimeButtonVariant.secondary,
                      height: 48,
                      onPressed: () => Navigator.of(context).pop(false),
                      child: const Text('Annuler'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: CimePillButton(
                      variant: CimeButtonVariant.danger,
                      height: 48,
                      onPressed: () => Navigator.of(context).pop(true),
                      child: const Text('Supprimer'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Positioned(
          top: CimeCloseButton.cornerInset,
          right: CimeCloseButton.cornerInset,
          child: CimeCloseButton(
            onTap: () => Navigator.of(context).pop(false),
          ),
        ),
      ],
    );
  }
}
