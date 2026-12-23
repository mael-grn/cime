import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/widgets/cime_close_button.dart';
import 'package:cime/widgets/cime_dock_swap_transition.dart';
import 'package:cime/widgets/cime_press_darken.dart';
import 'package:cime/widgets/deep_blue_relief.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';

/// Barre d'actions contextuelle (Floating Toolbar) de même hauteur que la barre
/// de navigation : un conteneur pilule commun reliant tous les boutons de même
/// couleur (style sélecteur segmenté), avec le bouton Fermer classique à droite.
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
  final bool allVisible;
  final VoidCallback onToggleVisibility;
  final VoidCallback onAddToFolder;
  final VoidCallback onDelete;
  final VoidCallback onClose;
  final bool showFolderAction;
  final VoidCallback? onTogglePin;
  final bool isPinned;

  static const double _barHeight = 70.0;
  static const double _segmentHeight = 54.0;
  static const double _segmentWidth = 56.0;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dividerColor = isDark
        ? AppColors.pureWhite.withAlpha(0x1C)
        : AppColors.inkBlack.withAlpha(0x10);

    return SafeArea(
      top: false,
      maintainBottomViewPadding: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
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
                  padding: const EdgeInsets.all(8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: <Widget>[
                      _LinkedSegmentButton(
                        tooltip: allVisible ? 'Masquer' : 'Afficher',
                        icon: allVisible
                            ? Icons.visibility_rounded
                            : Icons.visibility_off_rounded,
                        isActive: allVisible,
                        isDark: isDark,
                        onTap: onToggleVisibility,
                      ),
                      if (onTogglePin != null) ...<Widget>[
                        _SegmentDivider(color: dividerColor),
                        _LinkedSegmentButton(
                          tooltip: isPinned ? 'Désépingler' : 'Épingler',
                          icon: isPinned
                              ? Icons.push_pin_rounded
                              : Icons.push_pin_outlined,
                          isActive: isPinned,
                          isDark: isDark,
                          onTap: () => onTogglePin?.call(),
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
                              ? Row(
                                  key: const ValueKey<String>('folder_action'),
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    _SegmentDivider(color: dividerColor),
                                    _LinkedSegmentButton(
                                      tooltip: 'Dossier',
                                      icon: Icons.create_new_folder_rounded,
                                      isActive: false,
                                      isDark: isDark,
                                      onTap: onAddToFolder,
                                    ),
                                  ],
                                )
                              : const SizedBox.shrink(
                                  key: ValueKey<String>('folder_hidden'),
                                ),
                        ),
                      ),
                      _SegmentDivider(color: dividerColor),
                      _LinkedSegmentButton(
                        tooltip: 'Supprimer',
                        icon: Icons.delete_outline_rounded,
                        isActive: false,
                        isDark: isDark,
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

final class _SegmentDivider extends StatelessWidget {
  const _SegmentDivider({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1.0,
      height: 22.0,
      margin: const EdgeInsets.symmetric(horizontal: 2),
      color: color,
    );
  }
}

final class _LinkedSegmentButton extends StatelessWidget {
  const _LinkedSegmentButton({
    required this.tooltip,
    required this.icon,
    required this.isActive,
    required this.isDark,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final bool isActive;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = isActive ? AppColors.pureWhite : AppColors.primaryText(isDark);
    return Tooltip(
      message: tooltip,
      child: CimePressable(
        onTap: () {
          CimeHaptics.selection();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          width: TracksSelectionBar._segmentWidth,
          height: TracksSelectionBar._segmentHeight,
          alignment: Alignment.center,
          decoration: isActive
              ? DeepBlueRelief.decoration(
                  borderRadius: BorderRadius.circular(999),
                  withShadow: false,
                  isDark: isDark,
                )
              : BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  color: Colors.transparent,
                ),
          child: Icon(icon, size: 22, color: fg),
        ),
      ),
    );
  }
}
