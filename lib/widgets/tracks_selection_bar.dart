import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/widgets/cime_close_button.dart';
import 'package:cime/widgets/cime_dock_swap_transition.dart';
import 'package:cime/widgets/cime_press_darken.dart';
import 'package:cime/widgets/map_control_button.dart';

/// Rangée de boutons circulaires uniformes (sans barre conteneur, tous à la même
/// hauteur et taille que le bouton Fermer) affichée lorsque des éléments de la
/// Bibliothèque sont sélectionnés.
final class TracksSelectionBar extends StatelessWidget {
  const TracksSelectionBar({
    super.key,
    required this.visible,
    required this.allVisible,
    required this.onToggleVisibility,
    required this.onAddToFolder,
    required this.onDelete,
    required this.onClose,
    this.showFolderAction = true,
    this.onTogglePin,
    this.isPinned = false,
  });

  final bool visible;

  /// `true` uniquement si tous les éléments sélectionnés sont affichés sur la carte.
  /// En cas d'état mixte ou tous masqués, le bouton reste en état « masqué » et
  /// un appui affiche tous les éléments.
  final bool allVisible;
  final VoidCallback onToggleVisibility;
  final VoidCallback onAddToFolder;
  final VoidCallback onDelete;
  final VoidCallback onClose;
  final bool showFolderAction;
  final VoidCallback? onTogglePin;
  final bool isPinned;

  static const double _btnSize = 56.0;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      maintainBottomViewPadding: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: CimeDockSwapTransition(
          visible: visible,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Tooltip(
                message: allVisible ? 'Masquer' : 'Afficher',
                child: MapControlButton(
                  icon: allVisible
                      ? Icons.visibility_rounded
                      : Icons.visibility_off_rounded,
                  isActive: allVisible,
                  onTap: onToggleVisibility,
                ),
              ),
              if (onTogglePin != null) ...<Widget>[
                const SizedBox(width: 10),
                Tooltip(
                  message: isPinned ? 'Désépingler' : 'Épingler',
                  child: MapControlButton(
                    icon: isPinned
                        ? Icons.push_pin_rounded
                        : Icons.push_pin_outlined,
                    isActive: isPinned,
                    onTap: () => onTogglePin?.call(),
                  ),
                ),
              ],
              if (showFolderAction) ...<Widget>[
                const SizedBox(width: 10),
                Tooltip(
                  message: 'Dossier',
                  child: CimeCloseButton(
                    size: _btnSize,
                    iconSize: 23,
                    icon: Icons.create_new_folder_rounded,
                    onTap: onAddToFolder,
                  ),
                ),
              ],
              const SizedBox(width: 10),
              _DangerActionButton(
                size: _btnSize,
                tooltip: 'Supprimer',
                onTap: onDelete,
              ),
              const SizedBox(width: 10),
              CimeCloseButton(
                size: _btnSize,
                iconSize: 23,
                onTap: onClose,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final class _DangerActionButton extends StatelessWidget {
  const _DangerActionButton({
    required this.size,
    required this.tooltip,
    required this.onTap,
  });

  final double size;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Tooltip(
      message: tooltip,
      child: CimePressable(
        onTap: () {
          CimeHaptics.medium();
          onTap();
        },
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isDark
                ? AppColors.dangerRed.withAlpha(0x30)
                : AppColors.dangerRed.withAlpha(0x18),
            border: Border.all(
              color: AppColors.dangerRed.withAlpha(isDark ? 0x66 : 0x3D),
              width: 1.0,
            ),
          ),
          child: const Icon(
            Icons.delete_outline_rounded,
            size: 23,
            color: AppColors.dangerRed,
          ),
        ),
      ),
    );
  }
}
