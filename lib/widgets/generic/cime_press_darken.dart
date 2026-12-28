// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:async';
import 'package:material_ui/material_ui.dart';

/// Assombrissement instantané (sans transition) appliqué à n'importe quelle forme
/// de bouton via `BlendMode.srcATop`.
final class CimePressDarken extends StatelessWidget {
  const CimePressDarken({
    super.key,
    required this.isPressed,
    required this.child,
  });

  final bool isPressed;
  final Widget child;

  static const ColorFilter _darkenFilter = ColorFilter.mode(
    Color(0x33000000),
    BlendMode.srcATop,
  );

  @override
  Widget build(BuildContext context) {
    if (!isPressed) return child;
    return ColorFiltered(
      colorFilter: _darkenFilter,
      child: child,
    );
  }
}

/// Enveloppe tactile générique qui assombrit instantanément son enfant dès l'appui
/// (même très bref, grâce à un maintien minimal de 70 ms) sans aucune transition.
/// Si [overlayBorderRadius] est fourni, applique un voile léger sans `saveLayer`
/// (évite tout flicker sur les cartes contenant des aperçus cartographiques).
final class CimePressable extends StatefulWidget {
  const CimePressable({
    super.key,
    required this.onTap,
    required this.child,
    this.behavior = HitTestBehavior.opaque,
    this.overlayBorderRadius,
  });

  final VoidCallback? onTap;
  final Widget child;
  final HitTestBehavior behavior;
  final BorderRadius? overlayBorderRadius;

  @override
  State<CimePressable> createState() => _CimePressableState();
}

final class _CimePressableState extends State<CimePressable> {
  static const Duration _minVisiblePress = Duration(milliseconds: 70);

  bool _pressed = false;
  DateTime? _pressedAt;
  Offset? _downPosition;
  Timer? _releaseTimer;

  void _handleDown(Offset position) {
    _releaseTimer?.cancel();
    _downPosition = position;
    _pressedAt = DateTime.now();
    if (!_pressed) {
      setState(() => _pressed = true);
    }
  }

  void _handleMove(Offset position) {
    final start = _downPosition;
    if (start != null && (position - start).distance > 10.0) {
      _downPosition = null;
      _releaseTimer?.cancel();
      if (_pressed) {
        setState(() => _pressed = false);
      }
    }
  }

  void _handleRelease() {
    _downPosition = null;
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

  @override
  void dispose() {
    _releaseTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final activePressed = _pressed && enabled;
    final radius = widget.overlayBorderRadius;

    final Widget content = radius != null
        ? Stack(
            children: <Widget>[
              widget.child,
              if (activePressed)
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0x28000000),
                        borderRadius: radius,
                      ),
                    ),
                  ),
                ),
            ],
          )
        : CimePressDarken(
            isPressed: activePressed,
            child: widget.child,
          );

    return Listener(
      behavior: widget.behavior,
      onPointerDown: enabled ? (e) => _handleDown(e.position) : null,
      onPointerMove: enabled ? (e) => _handleMove(e.position) : null,
      onPointerUp: enabled ? (_) => _handleRelease() : null,
      onPointerCancel: enabled ? (_) => _handleRelease() : null,
      child: GestureDetector(
        behavior: widget.behavior,
        onTap: widget.onTap,
        child: content,
      ),
    );
  }
}
