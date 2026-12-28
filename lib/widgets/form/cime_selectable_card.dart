// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:cime/utils/cime_haptics.dart';

/// Enveloppe tactile épurée pour les éléments du Carnet :
/// - Assombrissement instantané à l'appui (`Listener` 0 ms, sans flicker)
/// - Appui long : déclenche la sélection avec retour haptique (le rendu visuel
///   de sélection est porté directement par la vignette de l'élément).
final class CimeSelectableCard extends StatefulWidget {
  const CimeSelectableCard({
    super.key,
    required this.isSelected,
    required this.onTap,
    required this.onLongPress,
    required this.child,
    this.borderRadius = 24.0,
    this.customBorderRadius,
  });

  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final Widget child;
  final double borderRadius;
  final BorderRadius? customBorderRadius;

  @override
  State<CimeSelectableCard> createState() => _CimeSelectableCardState();
}

final class _CimeSelectableCardState extends State<CimeSelectableCard> {
  static const Duration _minVisiblePress = Duration(milliseconds: 70);

  bool _pressed = false;
  DateTime? _pressedAt;
  Offset? _downGlobal;
  Timer? _releaseTimer;

  @override
  void dispose() {
    _releaseTimer?.cancel();
    super.dispose();
  }

  void _handlePointerDown(PointerDownEvent event) {
    _releaseTimer?.cancel();
    _downGlobal = event.position;
    _pressedAt = DateTime.now();
    if (!_pressed) {
      setState(() => _pressed = true);
    }
  }

  void _handlePointerMove(PointerMoveEvent event) {
    final start = _downGlobal;
    if (start != null && (event.position - start).distance > 10.0) {
      _downGlobal = null;
      _releaseTimer?.cancel();
      if (_pressed) {
        setState(() => _pressed = false);
      }
    }
  }

  void _handlePointerUpOrCancel() {
    _downGlobal = null;
    final pressedAt = _pressedAt;
    final elapsed = pressedAt != null
        ? DateTime.now().difference(pressedAt)
        : _minVisiblePress;
    final remaining = _minVisiblePress - elapsed;

    if (remaining > Duration.zero) {
      _releaseTimer?.cancel();
      _releaseTimer = Timer(remaining, () {
        if (mounted && _pressed) {
          setState(() => _pressed = false);
        }
      });
    } else if (_pressed) {
      setState(() => _pressed = false);
    }
  }

  void _handleLongPress() {
    CimeHaptics.medium();
    widget.onLongPress();
  }

  @override
  Widget build(BuildContext context) {
    final radius =
        widget.customBorderRadius ?? BorderRadius.circular(widget.borderRadius);

    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: _handlePointerDown,
      onPointerMove: _handlePointerMove,
      onPointerUp: (_) => _handlePointerUpOrCancel(),
      onPointerCancel: (_) => _handlePointerUpOrCancel(),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          CimeHaptics.selection();
          widget.onTap();
        },
        onLongPress: _handleLongPress,
        child: Stack(
          children: <Widget>[
            widget.child,
            if (_pressed)
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.black.withAlpha(0x28),
                      borderRadius: radius,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
