import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/widgets/cime_close_button.dart';
import 'package:cime/widgets/cime_dock_swap_transition.dart';
import 'package:cime/widgets/cime_press_darken.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';

/// Barre d'actions pilule remplaçant la barre de navigation lorsque des éléments
/// du Carnet sont sélectionnés : vrais boutons ronds classiques (Afficher,
/// Masquer, Dossier, Supprimer) + bouton Fermer à droite.
final class TracksSelectionBar extends StatelessWidget {
  const TracksSelectionBar({
    super.key,
    required this.visible,
    required this.onShowOnMap,
    required this.onHideFromMap,
    required this.onAddToFolder,
    required this.onDelete,
    required this.onClose,
    this.showFolderAction = true,
    this.onTogglePin,
    this.isPinned = false,
  });

  final bool visible;
  final VoidCallback onShowOnMap;
  final VoidCallback onHideFromMap;
  final VoidCallback onAddToFolder;
  final VoidCallback onDelete;
  final VoidCallback onClose;
  final bool showFolderAction;
  final VoidCallback? onTogglePin;
  final bool isPinned;

  static const double _barHeight = 70.0;
  static const double _btnSize = 50.0;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SafeArea(
      top: false,
      maintainBottomViewPadding: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        child: CimeDockSwapTransition(
          visible: visible,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              SizedBox(
                height: _barHeight,
                child: FrostedGlassSurface(
                  borderRadius: BorderRadius.circular(
                    AppDimensions.pillRadius,
                  ),
                  blueSheen: true,
                  softSheen: !isDark,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: <Widget>[
                      Tooltip(
                        message: 'Afficher',
                        child: CimeCloseButton(
                          size: _btnSize,
                          iconSize: 22,
                          icon: Icons.visibility_rounded,
                          onTap: onShowOnMap,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Tooltip(
                        message: 'Masquer',
                        child: CimeCloseButton(
                          size: _btnSize,
                          iconSize: 22,
                          icon: Icons.visibility_off_rounded,
                          onTap: onHideFromMap,
                        ),
                      ),
                      if (showFolderAction) ...<Widget>[
                        const SizedBox(width: 8),
                        Tooltip(
                          message: 'Dossier',
                          child: CimeCloseButton(
                            size: _btnSize,
                            iconSize: 22,
                            icon: Icons.create_new_folder_rounded,
                            onTap: onAddToFolder,
                          ),
                        ),
                      ],
                      if (onTogglePin != null) ...<Widget>[
                        const SizedBox(width: 8),
                        Tooltip(
                          message: isPinned ? 'Désépingler' : 'Épingler',
                          child: CimeCloseButton(
                            size: _btnSize,
                            iconSize: 22,
                            icon: isPinned
                                ? Icons.push_pin_rounded
                                : Icons.push_pin_outlined,
                            onTap: onTogglePin!,
                          ),
                        ),
                      ],
                      const SizedBox(width: 8),
                      _DangerActionButton(
                        size: _btnSize,
                        tooltip: 'Supprimer',
                        onTap: onDelete,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              CimeCloseButton(
                size: _barHeight,
                iconSize: 24,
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
    return Tooltip(
      message: tooltip,
      child: CimePressable(
        overlayBorderRadius: BorderRadius.circular(size * 0.5),
        onTap: () {
          CimeHaptics.selection();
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
            Icons.delete_rounded,
            size: 22,
            color: AppColors.pureWhite,
          ),
        ),
      ),
    );
  }
}
