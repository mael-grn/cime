// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/widgets/generic/deep_blue_relief.dart';

/// Option générique pour le sélecteur segmenté global `CimeSegmentedControl`.
final class CimeSegmentOption<T> {
  const CimeSegmentOption({
    required this.value,
    required this.label,
    this.subtitle,
  });

  final T value;
  final String label;
  final String? subtitle;
}

/// Sélecteur segmenté Material 3 Expressive (Connected Button Group) :
/// - Chaque option est un bouton secondaire indépendant séparé par un espace fin
///   (coins extérieurs arrondis, coins intérieurs à `8 px`)
/// - L'option active adopte la couleur primaire (`DeepBlueRelief`) et devient
///   entièrement arrondie (full pill) avec morphing élastique.
final class CimeSegmentedControl<T> extends StatefulWidget {
  const CimeSegmentedControl({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
    this.height = 48.0,
    this.fontSize = 14.0,
  });

  final List<CimeSegmentOption<T>> options;
  final T selected;
  final ValueChanged<T> onSelected;
  final double height;
  final double fontSize;

  @override
  State<CimeSegmentedControl<T>> createState() =>
      _CimeSegmentedControlState<T>();
}

final class _CimeSegmentedControlState<T>
    extends State<CimeSegmentedControl<T>> {
  static const double _gap = 3.0;
  static const double _innerRadius = 8.0;
  static const double _pressedRadius = 11.0;

  int? _pressedIndex;

  BorderRadius _borderRadiusFor({
    required int index,
    required int count,
    required bool isSelected,
    required bool isPressed,
  }) {
    final full = Radius.circular(widget.height * 0.5);
    if (isSelected) {
      final r = isPressed ? const Radius.circular(_pressedRadius) : full;
      return BorderRadius.all(r);
    }

    final inner = Radius.circular(isPressed ? _pressedRadius : _innerRadius);
    final left = index == 0 ? full : inner;
    final right = index == count - 1 ? full : inner;
    return BorderRadius.horizontal(left: left, right: right);
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.options.length;
    if (count == 0) return const SizedBox.shrink();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryBg = DeepBlueRelief.colorFor(isDark);
    final secondaryBg =
        isDark ? AppColors.darkPillIdle : AppColors.pillIdleLight;
    final secondaryFg = AppColors.primaryText(isDark);
    final secondarySubFg = AppColors.secondaryText(isDark);

    return SizedBox(
      height: widget.height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (var i = 0; i < count; i++) ...<Widget>[
            Expanded(
              child: _ExpressiveSegmentButton(
                label: widget.options[i].label,
                subtitle: widget.options[i].subtitle,
                selected: widget.options[i].value == widget.selected,
                pressed: _pressedIndex == i,
                fontSize: widget.fontSize,
                borderRadius: _borderRadiusFor(
                  index: i,
                  count: count,
                  isSelected: widget.options[i].value == widget.selected,
                  isPressed: _pressedIndex == i,
                ),
                backgroundColor: widget.options[i].value == widget.selected
                    ? primaryBg
                    : secondaryBg,
                foregroundColor: widget.options[i].value == widget.selected
                    ? AppColors.pureWhite
                    : secondaryFg,
                subtitleColor: widget.options[i].value == widget.selected
                    ? AppColors.pureWhite.withAlpha(195)
                    : secondarySubFg,
                onPressChanged: (down) {
                  if (down && _pressedIndex != i) {
                    setState(() => _pressedIndex = i);
                  } else if (!down && _pressedIndex == i) {
                    setState(() => _pressedIndex = null);
                  }
                },
                onTap: () {
                  if (widget.options[i].value == widget.selected) return;
                  CimeHaptics.selection();
                  widget.onSelected(widget.options[i].value);
                },
              ),
            ),
            if (i < count - 1) const SizedBox(width: _gap),
          ],
        ],
      ),
    );
  }
}

final class _ExpressiveSegmentButton extends StatelessWidget {
  const _ExpressiveSegmentButton({
    required this.label,
    this.subtitle,
    required this.selected,
    required this.pressed,
    required this.fontSize,
    required this.borderRadius,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.subtitleColor,
    required this.onPressChanged,
    required this.onTap,
  });

  final String label;
  final String? subtitle;
  final bool selected;
  final bool pressed;
  final double fontSize;
  final BorderRadius borderRadius;
  final Color backgroundColor;
  final Color foregroundColor;
  final Color subtitleColor;
  final ValueChanged<bool> onPressChanged;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sub = subtitle;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => onPressChanged(true),
      onTapUp: (_) => onPressChanged(false),
      onTapCancel: () => onPressChanged(false),
      onTap: onTap,
      child: AnimatedContainer(
        duration: pressed
            ? AppAnimations.expressiveFastDuration
            : AppAnimations.expressiveDefaultDuration,
        curve: pressed
            ? Curves.easeOutCubic
            : AppAnimations.expressiveSpringCurve,
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: borderRadius,
        ),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: sub == null
            ? AnimatedDefaultTextStyle(
                duration: AppAnimations.expressiveFastDuration,
                curve: Curves.easeOutCubic,
                style: TextStyle(
                  fontSize: fontSize,
                  fontWeight: FontWeight.w600,
                  color: foregroundColor,
                ),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  AnimatedDefaultTextStyle(
                    duration: AppAnimations.expressiveFastDuration,
                    curve: Curves.easeOutCubic,
                    style: TextStyle(
                      fontSize: fontSize,
                      height: 1.1,
                      fontWeight: FontWeight.w600,
                      color: foregroundColor,
                    ),
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(height: 1.5),
                  AnimatedDefaultTextStyle(
                    duration: AppAnimations.expressiveFastDuration,
                    curve: Curves.easeOutCubic,
                    style: TextStyle(
                      fontSize: 10.5,
                      height: 1.1,
                      fontWeight: FontWeight.w500,
                      fontFeatures: const <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                      color: subtitleColor,
                    ),
                    child: Text(
                      sub,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
