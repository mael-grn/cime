import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/dialogs/cime_bottom_sheet.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/widgets/cime_close_button.dart';
import 'package:cime/widgets/cime_pill_button.dart';

/// Demande confirmation avant de supprimer une sortie hors-ligne téléchargée.
final class ConfirmDeleteOutingDialog extends StatelessWidget {
  const ConfirmDeleteOutingDialog({super.key});

  static Future<bool> show(BuildContext context) async {
    final result = await CimeBottomSheet.show<bool>(
      context,
      builder: (_) => const ConfirmDeleteOutingDialog(),
    );
    return result == true;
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
                  'Supprimer la sortie ?',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: titleColor,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Toutes les données hors-ligne (cartes, calques et prévisions neige) de cette sortie seront définitivement supprimées.',
                style: TextStyle(fontSize: 13.5, color: mutedColor),
              ),
              const SizedBox(height: 20),
              CimePillButton(
                variant: CimeButtonVariant.secondary,
                onPressed: () {
                  CimeHaptics.selection();
                  Navigator.of(context).pop(false);
                },
                child: const Text('Annuler'),
              ),
              const SizedBox(height: 10),
              CimePillButton(
                variant: CimeButtonVariant.danger,
                onPressed: () {
                  CimeHaptics.medium();
                  Navigator.of(context).pop(true);
                },
                child: const Text('Supprimer'),
              ),
            ],
          ),
        ),
        Positioned(
          top: 14,
          right: 14,
          child: CimeCloseButton(
            onTap: () => Navigator.of(context).pop(false),
          ),
        ),
      ],
    );
  }
}
