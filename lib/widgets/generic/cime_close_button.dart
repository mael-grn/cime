// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/widgets/generic/cime_press_darken.dart';
import 'package:cime/widgets/generic/deep_blue_relief.dart';

/// Bouton circulaire flat + Material 3 Expressive :
/// - Morphing fluide cercle ↔ squircle à l'appui
/// - Rebond élastique d'échelle (`expressiveSpringCurve`) au relâchement.
final class CimeCloseButton extends StatefulWidget {
  const CimeCloseButton({
    super.key,
    required this.onTap,
    this.size = 38.0,
    this.icon = Icons.close_rounded,
    this.iconSize = 20.0,
    this.isPrimary,
  });

  final VoidCallback onTap;
  final double size;
  final IconData icon;
  final double iconSize;
  final bool? isPrimary;

  /// Distance identique entre le bord haut et le bord droit de toutes les popups.
  static const double cornerInset = 14.0;

  @override
  State<CimeCloseButton> createState() => _CimeCloseButtonState();
}

final class _CimeCloseButtonState extends State<CimeCloseButton> {
  static const Duration _minMorphHold = Duration(milliseconds: 110);

  bool _isPressed = false;
  DateTime? _pressedAt;
  Timer? _releaseTimer;

  void _onDown() {
    _releaseTimer?.cancel();
    _pressedAt = DateTime.now();
    if (!_isPressed) setState(() => _isPressed = true);
  }

  void _onUp() {
    final pressedAt = _pressedAt;
    final elapsed = pressedAt != null
        ? DateTime.now().difference(pressedAt)
        : _minMorphHold;
    final remaining = _minMorphHold - elapsed;
    if (remaining > Duration.zero) {
      _releaseTimer?.cancel();
      _releaseTimer = Timer(remaining, () {
        if (mounted && _isPressed) setState(() => _isPressed = false);
      });
    } else if (_isPressed) {
      setState(() => _isPressed = false);
    }
  }

  @override
  void dispose() {
    _releaseTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final usePrimary = widget.isPrimary ?? false;
    final iconColor = usePrimary
        ? AppColors.pureWhite
        : (isDark ? AppColors.snowWhite : AppColors.inkBlack);
    final bgColor = usePrimary
        ? DeepBlueRelief.colorFor(isDark)
        : (isDark ? AppColors.darkPillIdle : AppColors.pillIdleLight);
    final targetRadius =
        _isPressed ? (widget.size * 0.28) : (widget.size * 0.5);

    return Listener(
      onPointerDown: (_) => _onDown(),
      onPointerUp: (_) => _onUp(),
      onPointerCancel: (_) => _onUp(),
      child: AnimatedScale(
        scale: _isPressed ? 0.90 : 1.0,
        duration: _isPressed
            ? const Duration(milliseconds: 130)
            : AppAnimations.expressiveDefaultDuration,
        curve: _isPressed
            ? Curves.easeOutCubic
            : AppAnimations.expressiveSpringCurve,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(end: targetRadius),
          duration: _isPressed
              ? const Duration(milliseconds: 160)
              : const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          builder: (context, radius, child) {
            final borderRadius = BorderRadius.circular(radius);
            return CimePressable(
              overlayBorderRadius: borderRadius,
              onTap: () {
                CimeHaptics.selection();
                widget.onTap();
              },
              child: Container(
                width: widget.size,
                height: widget.size,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: borderRadius,
                ),
                child: child,
              ),
            );
          },
          child: Icon(
            widget.icon,
            size: widget.iconSize,
            color: iconColor,
          ),
        ),
      ),
    );
  }
}
