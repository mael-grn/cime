// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/widgets/generic/cime_close_button.dart';
import 'package:cime/widgets/generic/cime_dock_swap_transition.dart';
import 'package:cime/widgets/generic/deep_blue_relief.dart';
import 'package:cime/widgets/generic/frosted_glass_surface.dart';

/// Barre d'actions contextuelle Material 3 Expressive (Connected Button Group) :
/// - Conteneur pilule verre dépoli de même hauteur que la barre de navigation (`70 px`)
/// - Boutons distincts sur fond secondaire, séparés par une micro-marge (`3 px`)
/// - Coins intérieurs petits (`6 px`), coins aux extrémités très arrondis (`27 px`),
///   boutons actifs entièrement arrondis (`full rounded`)
/// - À l'appui, le bouton s'élargit fluidement et repousse les boutons voisins
/// - Seul le bouton Fermer classique reste détaché à droite.
final class TracksSelectionBar extends StatefulWidget {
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

  @override
  State<TracksSelectionBar> createState() => _TracksSelectionBarState();
}

final class _TracksSelectionBarState extends State<TracksSelectionBar> {
  static const double _barHeight = 70.0;
  static const double _btnHeight = 54.0;
  static const double _idleWidth = 54.0;
  static const double _pressedWidth = 66.0;
  static const double _gap = 3.0;
  static const double _outerR = 27.0;
  static const double _innerR = 6.0;

  String? _pressedId;

  void _setPressed(String? id) {
    if (_pressedId == id) return;
    setState(() => _pressedId = id);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final secondaryBg = isDark
        ? AppColors.surfaceDarkTranslucent
        : AppColors.pillIdleLight;

    final buttons = <_ConnectedAction>[
      _ConnectedAction(
        id: 'visibility',
        tooltip: widget.allVisible ? 'Masquer' : 'Afficher',
        icon: widget.allVisible
            ? Icons.visibility_rounded
            : Icons.visibility_off_rounded,
        isActive: widget.allVisible,
        onTap: widget.onToggleVisibility,
      ),
      if (widget.onTogglePin != null)
        _ConnectedAction(
          id: 'pin',
          tooltip: widget.isPinned ? 'Désépingler' : 'Épingler',
          icon: Icons.push_pin_rounded,
          isActive: widget.isPinned,
          onTap: () => widget.onTogglePin?.call(),
        ),
      _ConnectedAction(
        id: 'folder',
        tooltip: 'Dossier',
        icon: Icons.create_new_folder_rounded,
        isActive: false,
        enabled: widget.showFolderAction,
        onTap: widget.onAddToFolder,
      ),
      _ConnectedAction(
        id: 'delete',
        tooltip: 'Supprimer',
        icon: Icons.delete_rounded,
        isActive: false,
        onTap: widget.onDelete,
      ),
    ];

    return SafeArea(
      top: false,
      maintainBottomViewPadding: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
        child: CimeDockSwapTransition(
          visible: widget.visible,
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
                  child: AnimatedSize(
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.center,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: <Widget>[
                        for (var i = 0; i < buttons.length; i++) ...<Widget>[
                          if (i > 0) const SizedBox(width: _gap),
                          _ExpressiveConnectedButton(
                            key: ValueKey<String>('cab_${buttons[i].id}'),
                            action: buttons[i],
                            isFirst: i == 0,
                            isLast: i == buttons.length - 1,
                            isPressed: _pressedId == buttons[i].id,
                            idleWidth: _idleWidth,
                            pressedWidth: _pressedWidth,
                            height: _btnHeight,
                            outerRadius: _outerR,
                            innerRadius: _innerR,
                            secondaryBg: secondaryBg,
                            isDark: isDark,
                            onPressChanged: (down) =>
                                _setPressed(down ? buttons[i].id : null),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              CimeCloseButton(
                size: _barHeight,
                iconSize: 24,
                isPrimary: true,
                onTap: widget.onClose,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final class _ConnectedAction {
  const _ConnectedAction({
    required this.id,
    required this.tooltip,
    required this.icon,
    required this.isActive,
    required this.onTap,
    this.enabled = true,
  });

  final String id;
  final String tooltip;
  final IconData icon;
  final bool isActive;
  final bool enabled;
  final VoidCallback onTap;
}

final class _ExpressiveConnectedButton extends StatelessWidget {
  const _ExpressiveConnectedButton({
    super.key,
    required this.action,
    required this.isFirst,
    required this.isLast,
    required this.isPressed,
    required this.idleWidth,
    required this.pressedWidth,
    required this.height,
    required this.outerRadius,
    required this.innerRadius,
    required this.secondaryBg,
    required this.isDark,
    required this.onPressChanged,
  });

  final _ConnectedAction action;
  final bool isFirst;
  final bool isLast;
  final bool isPressed;
  final double idleWidth;
  final double pressedWidth;
  final double height;
  final double outerRadius;
  final double innerRadius;
  final Color secondaryBg;
  final bool isDark;
  final ValueChanged<bool> onPressChanged;

  @override
  Widget build(BuildContext context) {
    final enabled = action.enabled;
    final fg = action.isActive
        ? AppColors.pureWhite
        : AppColors.primaryText(isDark);

    // Actif ou pressé → full rounded ; sinon grand rayon aux extrémités, petit à l'intérieur.
    final fullRound = enabled && (action.isActive || isPressed);
    final leftR = Radius.circular(
      (fullRound || isFirst) ? outerRadius : innerRadius,
    );
    final rightR = Radius.circular(
      (fullRound || isLast) ? outerRadius : innerRadius,
    );
    final radius = BorderRadius.only(
      topLeft: leftR,
      bottomLeft: leftR,
      topRight: rightR,
      bottomRight: rightR,
    );

    return Tooltip(
      message: action.tooltip,
      child: IgnorePointer(
        ignoring: !enabled,
        child: AnimatedOpacity(
          opacity: enabled ? 1.0 : 0.36,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) => onPressChanged(true),
            onTapUp: (_) {
              onPressChanged(false);
              CimeHaptics.selection();
              action.onTap();
            },
            onTapCancel: () => onPressChanged(false),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 190),
              curve: Curves.easeOutCubic,
              width: (enabled && isPressed) ? pressedWidth : idleWidth,
              height: height,
              alignment: Alignment.center,
              decoration: action.isActive
                  ? DeepBlueRelief.decoration(
                      borderRadius: radius,
                      withShadow: false,
                      isDark: isDark,
                    )
                  : BoxDecoration(
                      color: secondaryBg,
                      borderRadius: radius,
                    ),
              child: Icon(action.icon, size: 22, color: fg),
            ),
          ),
        ),
      ),
    );
  }
}
