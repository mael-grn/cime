import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/dialogs/cime_bottom_sheet.dart';
import 'package:cime/models/track.dart';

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
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppColors.deepMidnightBlue,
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
                      backgroundColor: AppColors.slope40,
                      foregroundColor: AppColors.pureWhite,
                      shape: const StadiumBorder(),
                      elevation: 0,
                    ),
                    onPressed: () {
                      HapticFeedback.mediumImpact();
                      Navigator.of(context).pop(true);
                    },
                    child: const Text('Supprimer'),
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
