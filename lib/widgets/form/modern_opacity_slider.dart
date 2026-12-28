// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/widgets/generic/deep_blue_relief.dart';

/// Slider classique Material 3 Expressive (100 % flat, piste statique) :
/// - Piste active et piste inactive épaisses et arrondies, séparées du curseur
///   par un espace net de chaque côté
/// - Curseur vertical en pilule élancée qui s'affine et s'étire au glissement
/// - Bulle de valeur plate qui jaillit au-dessus du doigt avec ressort M3E
final class ModernOpacitySlider extends StatefulWidget {
  const ModernOpacitySlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 0.15,
    this.max = 0.95,
    this.labelBuilder,
  });

  final double value;
  final ValueChanged<double> onChanged;
  final double min;
  final double max;
  final String Function(double value)? labelBuilder;

  @override
  State<ModernOpacitySlider> createState() => _ModernOpacitySliderState();
}

final class _ModernOpacitySliderState extends State<ModernOpacitySlider> {
  static const int _hapticSteps = 48;
  static const double _handlePad = 10.0;

  bool _isDragging = false;
  int _lastHapticStep = -1;

  double get _normalized =>
      ((widget.value - widget.min) / (widget.max - widget.min)).clamp(0.0, 1.0);

  void _updateFromLocalX(
    double localX,
    double width, {
    required bool progressiveHaptics,
  }) {
    final usable = (width - _handlePad * 2).clamp(1.0, width);
    final ratio = ((localX - _handlePad) / usable).clamp(0.0, 1.0);
    final step = (ratio * _hapticSteps).round();
    if (progressiveHaptics && step != _lastHapticStep) {
      _lastHapticStep = step;
      CimeHaptics.sliderTick(ratio);
    }
    final next = widget.min + ratio * (widget.max - widget.min);
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final normalized = _normalized;
    final clampedValue = widget.value.clamp(widget.min, widget.max);
    final labelText = widget.labelBuilder?.call(clampedValue) ??
        '${(clampedValue * 100).round()} %';
    final activeColor = DeepBlueRelief.colorFor(isDark);
    final inactiveColor =
        isDark ? AppColors.darkPillIdle : AppColors.pillIdleLight;
    final pillRadius = BorderRadius.circular(AppDimensions.pillRadius);

    return LayoutBuilder(
      builder: (context, constraints) {
        final trackWidth = constraints.maxWidth;

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (details) {
            final usable = (trackWidth - _handlePad * 2).clamp(1.0, trackWidth);
            final ratio = ((details.localPosition.dx - _handlePad) / usable)
                .clamp(0.0, 1.0);
            CimeHaptics.sliderTick(ratio);
            _updateFromLocalX(
              details.localPosition.dx,
              trackWidth,
              progressiveHaptics: false,
            );
          },
          onHorizontalDragStart: (details) {
            final usable = (trackWidth - _handlePad * 2).clamp(1.0, trackWidth);
            final ratio = ((details.localPosition.dx - _handlePad) / usable)
                .clamp(0.0, 1.0);
            _lastHapticStep = (ratio * _hapticSteps).round();
            CimeHaptics.sliderTick(ratio);
            setState(() => _isDragging = true);
            _updateFromLocalX(
              details.localPosition.dx,
              trackWidth,
              progressiveHaptics: false,
            );
          },
          onHorizontalDragUpdate: (details) {
            _updateFromLocalX(
              details.localPosition.dx,
              trackWidth,
              progressiveHaptics: true,
            );
          },
          onHorizontalDragEnd: (_) {
            _lastHapticStep = -1;
            setState(() => _isDragging = false);
          },
          onHorizontalDragCancel: () {
            _lastHapticStep = -1;
            setState(() => _isDragging = false);
          },
          child: SizedBox(
            height: 48,
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: normalized),
              duration: _isDragging
                  ? Duration.zero
                  : AppAnimations.expressiveFastDuration,
              curve: Curves.easeOutCubic,
              builder: (context, animatedRatio, _) {
                return TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: _isDragging ? 1.0 : 0.0),
                  duration: AppAnimations.expressiveFastDuration,
                  curve: AppAnimations.expressiveSpringCurve,
                  builder: (context, dragT, _) {
                    final usable =
                        (trackWidth - _handlePad * 2).clamp(1.0, trackWidth);
                    final handleX = _handlePad + animatedRatio * usable;
                    final clampedDrag = dragT.clamp(0.0, 1.0);
                    final bubbleScale =
                        ui.lerpDouble(0.55, 1.0, dragT)?.clamp(0.0, 1.2) ??
                            0.55;
                    final bubbleY =
                        ui.lerpDouble(-18.0, -44.0, dragT) ?? -18.0;
                    const bubbleW = 64.0;
                    final bubbleLeft = (handleX - bubbleW * 0.5).clamp(
                      0.0,
                      (trackWidth - bubbleW).clamp(0.0, trackWidth),
                    );

                    return Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.centerLeft,
                      children: <Widget>[
                        CustomPaint(
                          size: Size(trackWidth, 48),
                          painter: _M3ExpressiveSliderPainter(
                            ratio: animatedRatio,
                            handlePad: _handlePad,
                            dragT: clampedDrag,
                            activeColor: activeColor,
                            inactiveColor: inactiveColor,
                          ),
                        ),
                        if (clampedDrag > 0.02)
                          Positioned(
                            left: bubbleLeft,
                            child: Transform.translate(
                              offset: Offset(0, bubbleY),
                              child: Transform.scale(
                                scale: bubbleScale,
                                child: Opacity(
                                  opacity: clampedDrag,
                                  child: IgnorePointer(
                                    child: Container(
                                      width: bubbleW,
                                      height: 34,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: activeColor,
                                        borderRadius: pillRadius,
                                      ),
                                      child: Text(
                                        labelText,
                                        maxLines: 1,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          fontFeatures: <FontFeature>[
                                            FontFeature.tabularFigures(),
                                          ],
                                          color: AppColors.pureWhite,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        );
      },
    );
  }
}

final class _M3ExpressiveSliderPainter extends CustomPainter {
  const _M3ExpressiveSliderPainter({
    required this.ratio,
    required this.handlePad,
    required this.dragT,
    required this.activeColor,
    required this.inactiveColor,
  });

  final double ratio;
  final double handlePad;
  final double dragT;
  final Color activeColor;
  final Color inactiveColor;

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height * 0.5;
    final usable = (size.width - handlePad * 2).clamp(1.0, size.width);
    final handleX = handlePad + ratio * usable;

    const double gap = 7.0;
    const double trackHeight = 14.0;
    const Radius outerRadius = Radius.circular(trackHeight * 0.5);
    const Radius innerRadius = Radius.circular(3.0);

    // 1. Piste inactive plate (à droite du curseur)
    final inactiveStart = handleX + gap;
    final inactiveEnd = size.width - handlePad + 4.0;
    if (inactiveEnd > inactiveStart + 2.0) {
      final inactiveRect = RRect.fromRectAndCorners(
        Rect.fromLTRB(
          inactiveStart,
          cy - trackHeight * 0.5,
          inactiveEnd,
          cy + trackHeight * 0.5,
        ),
        topLeft: innerRadius,
        bottomLeft: innerRadius,
        topRight: outerRadius,
        bottomRight: outerRadius,
      );
      canvas.drawRRect(
        inactiveRect,
        Paint()
          ..color = inactiveColor
          ..style = PaintingStyle.fill,
      );
    }

    // 2. Piste active plate (à gauche du curseur)
    final activeStart = handlePad - 4.0;
    final activeEnd = handleX - gap;
    if (activeEnd > activeStart + 2.0) {
      final activeRect = RRect.fromRectAndCorners(
        Rect.fromLTRB(
          activeStart,
          cy - trackHeight * 0.5,
          activeEnd,
          cy + trackHeight * 0.5,
        ),
        topLeft: outerRadius,
        bottomLeft: outerRadius,
        topRight: innerRadius,
        bottomRight: innerRadius,
      );
      canvas.drawRRect(
        activeRect,
        Paint()
          ..color = activeColor
          ..style = PaintingStyle.fill,
      );
    }

    // 3. Curseur vertical en pilule M3 Expressive
    final handleW = ui.lerpDouble(5.0, 3.5, dragT) ?? 5.0;
    final handleH = ui.lerpDouble(30.0, 36.0, dragT) ?? 30.0;
    final handleRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(handleX, cy),
        width: handleW,
        height: handleH,
      ),
      Radius.circular(handleW * 0.5),
    );
    canvas.drawRRect(
      handleRect,
      Paint()
        ..color = activeColor
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(_M3ExpressiveSliderPainter oldDelegate) =>
      oldDelegate.ratio != ratio ||
      oldDelegate.dragT != dragT ||
      oldDelegate.activeColor != activeColor ||
      oldDelegate.inactiveColor != inactiveColor;
}
