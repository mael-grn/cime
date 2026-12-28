// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/widgets/generic/cime_press_darken.dart';
import 'package:cime/widgets/generic/deep_blue_relief.dart';

/// Variantes visuelles du bouton pilule unifié de Cime.
enum CimeButtonVariant {
  /// Action principale unie (`deepMidnightBlue` / `darkAccentBlue`).
  primary,

  /// Action secondaire unie accordée au thème.
  secondary,

  /// Action destructive rouge carmin alpin.
  danger,
}

/// Composant unique 100 % flat + Material 3 Expressive :
/// - Morphing fluide pilule ↔ squircle à l'appui (avec maintien minimal pour
///   rester visible même sur un tap bref)
/// - Rebond élastique d'échelle (`expressiveSpringCurve`) au relâchement.
final class CimePillButton extends StatefulWidget {
  const CimePillButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.variant = CimeButtonVariant.primary,
    this.height = AppDimensions.buttonHeight,
    this.showNoise = false,
    this.expand = true,
    this.padding,
    this.restBorderRadius,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final CimeButtonVariant variant;
  final double height;
  final bool showNoise;
  final bool expand;
  final EdgeInsetsGeometry? padding;
  final double? restBorderRadius;

  @override
  State<CimePillButton> createState() => _CimePillButtonState();
}

final class _CimePillButtonState extends State<CimePillButton> {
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
    final isEnabled = widget.onPressed != null;
    final activePressed = _isPressed && isEnabled;
    final restRadius = widget.restBorderRadius ?? (widget.height * 0.5);
    final targetRadius = activePressed ? 13.0 : restRadius;

    final (Color bg, Color fg) = switch (widget.variant) {
      CimeButtonVariant.primary => (
          DeepBlueRelief.colorFor(isDark),
          AppColors.pureWhite,
        ),
      CimeButtonVariant.secondary => (
          isDark ? AppColors.darkPillIdle : AppColors.pillIdleLight,
          AppColors.primaryText(isDark),
        ),
      CimeButtonVariant.danger => (
          AppColors.dangerRed,
          AppColors.pureWhite,
        ),
    };

    return Listener(
      onPointerDown: isEnabled ? (_) => _onDown() : null,
      onPointerUp: (_) => _onUp(),
      onPointerCancel: (_) => _onUp(),
      child: AnimatedScale(
        scale: activePressed ? 0.97 : 1.0,
        duration: activePressed
            ? const Duration(milliseconds: 110)
            : const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(end: targetRadius),
          duration: activePressed
              ? const Duration(milliseconds: 140)
              : const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          builder: (context, radius, child) {
            final borderRadius = BorderRadius.circular(radius);
            return CimePressable(
              overlayBorderRadius: borderRadius,
              onTap: widget.onPressed,
              child: AnimatedOpacity(
                opacity: isEnabled ? 1.0 : 0.42,
                duration: const Duration(milliseconds: 200),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  width: widget.expand ? double.infinity : null,
                  height: widget.height,
                  padding: widget.padding,
                  decoration: BoxDecoration(
                    borderRadius: borderRadius,
                    color: bg,
                  ),
                  child: child,
                ),
              ),
            );
          },
          child: DefaultTextStyle.merge(
            style: TextStyle(
              color: fg,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
            child: IconTheme.merge(
              data: IconThemeData(color: fg, size: 20),
              child: Center(
                widthFactor: widget.expand ? null : 1.0,
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
