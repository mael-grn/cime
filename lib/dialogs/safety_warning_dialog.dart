import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/core/theme/app_typography.dart';

/// Clause de sécurité montagne obligatoire (GEMINI.md).
final class SafetyWarningDialog extends StatelessWidget {
  const SafetyWarningDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.pureWhite,
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppDimensions.sheetTopRadius),
        ),
      ),
      builder: (_) => const SafetyWarningDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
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
            const Text('Sécurité montagne', style: AppTypography.sectionTitle),
            const SizedBox(height: 16),
            const Text(
              'Les cartes de pentes et traces hivernales sont des aides à la '
              'décision, jamais une garantie de sécurité.\n\n'
              'Consultez systématiquement le BERA, emportez le matériel '
              'adapté (DVA, pelle, sonde) et évaluez les conditions réelles '
              'sur le terrain.',
              style: TextStyle(
                fontSize: 14,
                height: 1.5,
                color: AppColors.inkBlack,
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: AppDimensions.buttonHeight,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.inkBlack,
                  foregroundColor: AppColors.pureWhite,
                ),
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('COMPRIS'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
