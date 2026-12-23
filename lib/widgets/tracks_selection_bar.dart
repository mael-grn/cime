import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/utils/cime_haptics.dart';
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
        // Laisse l'espace à droite pour le bouton `+` pivoté en `×` (70 px).
        padding: const EdgeInsets.fromLTRB(16, 0, 96, 11),
        child: IgnorePointer(
          ignoring: !visible,
          child: AnimatedSlide(
            offset: visible ? Offset.zero : const Offset(0, 0.65),
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
            child: AnimatedOpacity(
              opacity: visible ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 220),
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
                  AnimatedSize(
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.center,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, animation) {
                        return FadeTransition(
                          opacity: animation,
                          child: ScaleTransition(
                            scale: Tween<double>(begin: 0.72, end: 1.0)
                                .animate(animation),
                            child: child,
                          ),
                        );
                      },
                      child: showFolderAction
                          ? Padding(
                              key: const ValueKey<String>('folder_action'),
                              padding: const EdgeInsets.only(left: 10),
                              child: Tooltip(
                                message: 'Dossier',
                                child: MapControlButton(
                                  icon: Icons.create_new_folder_rounded,
                                  isActive: false,
                                  onTap: onAddToFolder,
                                ),
                              ),
                            )
                          : const SizedBox.shrink(
                              key: ValueKey<String>('folder_hidden'),
                            ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  _DangerActionButton(
                    size: _btnSize,
                    tooltip: 'Supprimer',
                    onTap: onDelete,
                  ),
                ],
              ),
            ),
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
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.dangerRed,
          ),
          child: const Icon(
            Icons.delete_outline_rounded,
            size: 23,
            color: AppColors.pureWhite,
          ),
        ),
      ),
    );
  }
}
