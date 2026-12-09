import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/dialogs/cime_bottom_sheet.dart';

/// Choix retourné par [TracksAddDialog].
enum TracksAddAction { startActivity, addPoint, importGpx }

/// Popup officielle de l'onglet Traces pour lancer une activité GPS
/// ou importer manuellement un fichier GPX, ouvrable en morphisme depuis le bouton `+`.
final class TracksAddDialog extends StatelessWidget {
  const TracksAddDialog({super.key});

  static Future<TracksAddAction?> show(
    BuildContext context, {
    Rect? morphFromRect,
  }) {
    return CimeBottomSheet.show<TracksAddAction>(
      context,
      morphFromRect: morphFromRect,
      morphOriginIcon: morphFromRect != null ? Icons.add_rounded : null,
      builder: (_) => const TracksAddDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = isDark ? AppColors.snowWhite : AppColors.inkBlack;
    final secondaryBg =
        isDark ? const Color(0x1FFFFFFF) : const Color(0x140A0D14);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                'Ajouter',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: titleColor,
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  Navigator.of(context).maybePop();
                },
                behavior: HitTestBehavior.opaque,
                child: Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: secondaryBg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: titleColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _ActionPillButton(
            icon: Icons.play_arrow_rounded,
            label: 'Lancer une activité',
            backgroundColor: isDark
                ? AppColors.electricCobalt
                : AppColors.deepMidnightBlue,
            foregroundColor: AppColors.pureWhite,
            onTap: () {
              HapticFeedback.mediumImpact();
              Navigator.of(context).pop(TracksAddAction.startActivity);
            },
          ),
          const SizedBox(height: 10),
          _ActionPillButton(
            icon: Icons.place_rounded,
            label: 'Ajouter un point',
            backgroundColor: secondaryBg,
            foregroundColor: titleColor,
            onTap: () {
              HapticFeedback.selectionClick();
              Navigator.of(context).pop(TracksAddAction.addPoint);
            },
          ),
          const SizedBox(height: 10),
          _ActionPillButton(
            icon: Icons.upload_file_rounded,
            label: 'Importer un GPX',
            backgroundColor: secondaryBg,
            foregroundColor: titleColor,
            onTap: () {
              HapticFeedback.selectionClick();
              Navigator.of(context).pop(TracksAddAction.importGpx);
            },
          ),
        ],
      ),
    );
  }
}

final class _ActionPillButton extends StatelessWidget {
  const _ActionPillButton({
    required this.icon,
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: double.infinity,
        height: AppDimensions.buttonHeight,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(AppDimensions.pillRadius),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 22, color: foregroundColor),
            const SizedBox(width: 10),
            Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: foregroundColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
