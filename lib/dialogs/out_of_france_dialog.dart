import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/dialogs/cime_bottom_sheet.dart';

/// Popup minimaliste affichée lorsque la carte ou la position sort des limites
/// de la France, proposant de revenir sur la position par défaut (Chamonix).
final class OutOfFranceDialog extends StatelessWidget {
  const OutOfFranceDialog({super.key});

  static Future<bool> show(BuildContext context) async {
    final shouldReturn = await CimeBottomSheet.show<bool>(
      context,
      barrierDismissible: true,
      builder: (_) => const OutOfFranceDialog(),
    );
    return shouldReturn ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppDimensions.screenMargin,
        22,
        AppDimensions.screenMargin,
        22,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.iconContainerLight,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.public_off_rounded,
              size: 24,
              color: AppColors.deepMidnightBlue,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Hors des limites',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppColors.deepMidnightBlue,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Les cartes IGN couvrent uniquement la France.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: AppColors.neutralGray,
            ),
          ),
          const SizedBox(height: 22),
          SizedBox(
            width: double.infinity,
            height: AppDimensions.buttonHeight,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.deepMidnightBlue,
                foregroundColor: AppColors.pureWhite,
                shape: const StadiumBorder(),
                elevation: 0,
              ),
              onPressed: () {
                HapticFeedback.selectionClick();
                Navigator.of(context).pop(true);
              },
              child: const Text(
                'Revenir en France',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
