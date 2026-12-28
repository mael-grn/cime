// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/utils/cime_haptics.dart';

/// Roue horizontale tactile ultra-fluide (suivi du doigt 1:1 avec inertie et
/// aimantation douce) pour choisir l'heure de la journée (6h..21h).
final class SnowHourWheelPicker extends StatefulWidget {
  const SnowHourWheelPicker({
    super.key,
    required this.selectedHour,
    required this.onHourChanged,
    this.minHour = 6,
    this.maxHour = 21,
  });

  final int selectedHour;
  final ValueChanged<int> onHourChanged;
  final int minHour;
  final int maxHour;

  @override
  State<SnowHourWheelPicker> createState() => _SnowHourWheelPickerState();
}

final class _SnowHourWheelPickerState extends State<SnowHourWheelPicker> {
  late final PageController _ctrl;
  late double _page;
  late int _lastHapticHour;

  int get _count => widget.maxHour - widget.minHour + 1;

  int _indexForHour(int h) => (h - widget.minHour).clamp(0, _count - 1);

  @override
  void initState() {
    super.initState();
    final initial = _indexForHour(widget.selectedHour);
    _page = initial.toDouble();
    _lastHapticHour = widget.minHour + initial;
    _ctrl = PageController(
      initialPage: initial,
      viewportFraction: 0.145,
    );
    _ctrl.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(covariant SnowHourWheelPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedHour != widget.selectedHour &&
        widget.selectedHour != _lastHapticHour) {
      final target = _indexForHour(widget.selectedHour);
      _lastHapticHour = widget.minHour + target;
      if (_ctrl.hasClients) {
        _ctrl.animateToPage(
          target,
          duration: const Duration(milliseconds: 280),
          curve: AppAnimations.expressiveSpringCurve,
        );
      }
    }
  }

  void _onScroll() {
    if (!_ctrl.hasClients) return;
    final p = _ctrl.page;
    if (p == null) return;
    final idx = p.round().clamp(0, _count - 1);
    final h = widget.minHour + idx;
    if (h != _lastHapticHour) {
      _lastHapticHour = h;
      CimeHaptics.selection();
      widget.onHourChanged(h);
    }
    setState(() => _page = p);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);
    final secondaryText = AppColors.secondaryText(isDark);

    return SizedBox(
      height: 38,
      child: ShaderMask(
        shaderCallback: (bounds) => const LinearGradient(
          colors: <Color>[
            Colors.transparent,
            Colors.black,
            Colors.black,
            Colors.transparent,
          ],
          stops: <double>[0.0, 0.22, 0.78, 1.0],
        ).createShader(bounds),
        blendMode: BlendMode.dstIn,
        child: PageView.builder(
          controller: _ctrl,
          physics: const BouncingScrollPhysics(),
          itemCount: _count,
          itemBuilder: (context, index) {
            final dist = (index - _page).abs();
            final focus = math.max(0.0, 1.0 - dist / 3.2).clamp(0.0, 1.0);
            final smooth = focus * focus;
            final scale = 0.55 + 0.45 * focus;
            final opacity = smooth.clamp(0.0, 1.0);
            final h = widget.minHour + index;

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                _ctrl.animateToPage(
                  index,
                  duration: const Duration(milliseconds: 280),
                  curve: AppAnimations.expressiveSpringCurve,
                );
              },
              child: Center(
                child: Opacity(
                  opacity: opacity,
                  child: Transform.scale(
                    scale: scale,
                    child: Text(
                      '${h}h',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight:
                            dist < 0.5 ? FontWeight.w700 : FontWeight.w500,
                        letterSpacing: -0.4,
                        color: dist < 0.5 ? primaryText : secondaryText,
                      ),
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
