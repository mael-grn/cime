import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/dialogs/cime_bottom_sheet.dart';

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
          const Icon(
            Icons.upload_file_rounded,
            size: 28,
            color: AppColors.deepMidnightBlue,
          ),
          const SizedBox(height: 10),
          const Text(
            'Importer un GPX',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppColors.deepMidnightBlue,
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
                child: SizedBox(
                  height: 50,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFE6ECF5),
                      foregroundColor: AppColors.deepMidnightBlue,
                      shape: const StadiumBorder(),
                      elevation: 0,
                    ),
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      Navigator.of(context).pop(false);
                    },
                    child: const Text('Annuler'),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 50,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.deepMidnightBlue,
                      foregroundColor: AppColors.pureWhite,
                      shape: const StadiumBorder(),
                      elevation: 0,
                    ),
                    onPressed: () {
                      HapticFeedback.mediumImpact();
                      Navigator.of(context).pop(true);
                    },
                    child: const Text('Sélectionner'),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
