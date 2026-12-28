// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/widgets/generic/bottom_wave_fill.dart';
import 'package:cime/widgets/generic/cime_press_darken.dart';

/// Bouton bascule unifié à remplissage progressif depuis le bas (`BottomWaveFill`) :
/// - Inactif : surface secondaire lisse à léger relief bombé
/// - Actif : remplissage progressif bleu nuit / acier alpin avec transition
///   fluide de la couleur du contenu en blanc.
/// Réutilisé par `MapControlButton`, `ThemePickerDialog` et `TrackCardActionsRow`.
final class CimeWaveToggleButton extends StatefulWidget {
  const CimeWaveToggleButton({
    super.key,
    required this.isActive,
    required this.onTap,
    required this.builder,
    this.width,
    this.height = AppDimensions.buttonHeight,
    this.ignoreTapWhenActive = false,
    this.pressedScale = 0.96,
  });

  final bool isActive;
  final VoidCallback onTap;
  final Widget Function(BuildContext context, Color foregroundColor) builder;
  final double? width;
  final double height;
  final bool ignoreTapWhenActive;
  final double pressedScale;

  @override
  State<CimeWaveToggleButton> createState() => _CimeWaveToggleButtonState();
}

final class _CimeWaveToggleButtonState extends State<CimeWaveToggleButton> {
  static const Duration _fillDuration = AppAnimations.expressiveDefaultDuration;
  static const Duration _contentDuration = AppAnimations.expressiveFastDuration;
  static const Curve _curve = AppAnimations.expressiveSpringCurve;

  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isActive = widget.isActive;
    final disableTap = widget.ignoreTapWhenActive && isActive;
    final targetRadius = (_pressed || isActive) ? 14.0 : (widget.height * 0.5);
    final idleFg = AppColors.primaryText(isDark);

    return Listener(
      onPointerDown: disableTap ? null : (_) => setState(() => _pressed = true),
      onPointerUp: (_) {
        if (_pressed) setState(() => _pressed = false);
      },
      onPointerCancel: (_) {
        if (_pressed) setState(() => _pressed = false);
      },
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1.0,
        duration: _pressed
            ? const Duration(milliseconds: 130)
            : AppAnimations.expressiveDefaultDuration,
        curve: _pressed
            ? Curves.easeOutCubic
            : AppAnimations.expressiveSpringCurve,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(end: targetRadius),
          duration: _pressed
              ? const Duration(milliseconds: 150)
              : const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          builder: (context, radiusValue, _) {
            final clampedRadius = radiusValue.clamp(10.0, widget.height * 0.5);
            final borderRadius = BorderRadius.circular(clampedRadius);
            return CimePressable(
              overlayBorderRadius: borderRadius,
              onTap: disableTap
                  ? null
                  : () {
                      CimeHaptics.selection();
                      widget.onTap();
                    },
              child: SizedBox(
                width: widget.width,
                height: widget.height,
                child: ClipRRect(
                  borderRadius: borderRadius,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: borderRadius,
                      color: isDark
                          ? AppColors.darkSurface
                          : AppColors.pureWhite,
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: <Widget>[
                        Positioned.fill(
                          child: BottomWaveFill(
                            isActive: isActive,
                            duration: _fillDuration,
                            curve: AppAnimations.appleCurve,
                          ),
                        ),
                        TweenAnimationBuilder<Color?>(
                          tween: ColorTween(
                            end: isActive ? AppColors.pureWhite : idleFg,
                          ),
                          duration: _contentDuration,
                          curve: AppAnimations.appleCurve,
                          builder: (context, fgColor, _) {
                            return widget.builder(context, fgColor ?? idleFg);
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
