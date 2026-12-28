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
import 'package:cime/widgets/generic/cime_loader.dart';
import 'package:cime/widgets/generic/deep_blue_relief.dart';

/// Toggle officiel Cime :
/// - Remplissage organique depuis le bas (`BottomWaveFill`)
/// - Large pouce pilule liquide élastique au toucher (`66 × 36`)
/// - Glissement au doigt fluide avec activation dès l'arrivée en bout de course
/// - Repères techniques `|` / `○` gravés dans la piste
/// - Morphing en cercle `36 × 36` avec `CimeLoader` lorsque [isLoading] est actif.
final class ModernToggle extends StatefulWidget {
  const ModernToggle({
    super.key,
    required this.value,
    required this.onChanged,
    this.isLoading = false,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final bool isLoading;

  @override
  State<ModernToggle> createState() => _ModernToggleState();
}

final class _ModernToggleState extends State<ModernToggle> {
  static const Duration _fillDuration = Duration(milliseconds: 460);
  static const Duration _slideDuration = Duration(milliseconds: 320);
  static const Curve _curve = AppAnimations.appleCurve;
  static const double _dragTravel = 22.0;
  static const double _edgeThreshold = 0.92;

  bool _pressed = false;
  bool _dragging = false;
  bool _committedValue = false;
  double _dragFraction = 0.0;

  void _emitChange(bool next) {
    if (next) {
      CimeHaptics.toggleOn();
    } else {
      CimeHaptics.toggleOff();
    }
    widget.onChanged(next);
  }

  void _onHorizontalDragStart(DragStartDetails details) {
    setState(() {
      _dragging = true;
      _pressed = true;
      _committedValue = widget.value;
      _dragFraction = widget.value ? 1.0 : 0.0;
    });
  }

  void _onHorizontalDragUpdate(DragUpdateDetails details) {
    final nextFraction =
        (_dragFraction + details.delta.dx / _dragTravel).clamp(0.0, 1.0);
    bool nextCommitted = _committedValue;
    bool changed = false;

    if (!_committedValue && nextFraction >= _edgeThreshold) {
      nextCommitted = true;
      changed = true;
    } else if (_committedValue && nextFraction <= 1.0 - _edgeThreshold) {
      nextCommitted = false;
      changed = true;
    }

    setState(() {
      _dragFraction = nextFraction;
      _committedValue = nextCommitted;
    });

    if (changed) {
      _emitChange(nextCommitted);
    }
  }

  void _onHorizontalDragEnd([DragEndDetails? _]) {
    if (!_dragging && !_pressed) return;
    setState(() {
      _dragging = false;
      _pressed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(AppDimensions.pillRadius);
    final value = _dragging ? _committedValue : widget.value;
    final thumbAlignment = _dragging
        ? Alignment(_dragFraction * 2.0 - 1.0, 0.0)
        : (value ? Alignment.centerRight : Alignment.centerLeft);

    final isLoading = widget.isLoading;
    final trackBg =
        isDark ? AppColors.darkToggleTrack : AppColors.toggleTrackLight;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: isLoading ? null : (_) => setState(() => _pressed = true),
      onTapCancel: isLoading
          ? null
          : () {
              if (!_dragging) setState(() => _pressed = false);
            },
      onTapUp: (_) {
        if (_pressed) setState(() => _pressed = false);
        _emitChange(!widget.value);
      },
      onHorizontalDragStart: isLoading ? null : _onHorizontalDragStart,
      onHorizontalDragUpdate: isLoading ? null : _onHorizontalDragUpdate,
      onHorizontalDragEnd: isLoading ? null : _onHorizontalDragEnd,
      onHorizontalDragCancel: isLoading ? null : _onHorizontalDragEnd,
      child: SizedBox(
        width: 66,
        height: 36,
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            curve: _curve,
            width: isLoading ? 36 : 66,
            height: 36,
            decoration: BoxDecoration(
              borderRadius: radius,
              color: isLoading ? DeepBlueRelief.colorFor(isDark) : trackBg,
            ),
            child: ClipRRect(
              borderRadius: radius,
              child: isLoading
                  ? const Center(
                      child: CimeLoader(
                        size: 18,
                        color: AppColors.pureWhite,
                      ),
                    )
                  : Stack(
                      alignment: Alignment.center,
                      children: <Widget>[
                        Positioned.fill(
                          child: BottomWaveFill(
                            isActive: value,
                            duration: _fillDuration,
                            curve: _curve,
                          ),
                        ),
                        // Repère « I » (ON) gravé à gauche
                        Positioned(
                          left: 12,
                          child: AnimatedOpacity(
                            opacity: value ? 0.92 : 0.0,
                            duration: const Duration(milliseconds: 220),
                            child: Container(
                              width: 2.2,
                              height: 11,
                              decoration: BoxDecoration(
                                color: AppColors.pureWhite,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                        ),
                        // Repère « O » (OFF) gravé à droite
                        Positioned(
                          right: 10,
                          child: AnimatedOpacity(
                            opacity: value ? 0.0 : 0.55,
                            duration: const Duration(milliseconds: 220),
                            child: Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.primaryText(isDark),
                                  width: 2.0,
                                ),
                              ),
                            ),
                          ),
                        ),
                        // Pouce pilule liquide élastique
                        Padding(
                          padding: const EdgeInsets.all(3),
                          child: AnimatedAlign(
                            duration:
                                _dragging ? Duration.zero : _slideDuration,
                            curve: _curve,
                            alignment: thumbAlignment,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              curve: Curves.easeOut,
                              width: _pressed ? 42 : 36,
                              height: _pressed ? 28 : 30,
                              decoration: BoxDecoration(
                                color: AppColors.pureWhite,
                                borderRadius: radius,
                              ),
                            ),
                          ),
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
