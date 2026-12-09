import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';

/// Slider d'opacité moderne, fluide et 100 % flat :
/// - Piste pilule fine au repos (14px) qui s'élargit avec ressort (26px) au toucher
/// - Remplissage dégradé bleu nuit -> cobalt avec repère interne blanc et % live
/// - Suivi instantané 1:1 sous le doigt en glissement + transition fluide au tap.
final class ModernOpacitySlider extends StatefulWidget {
  const ModernOpacitySlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 0.15,
    this.max = 0.95,
  });

  final double value;
  final ValueChanged<double> onChanged;
  final double min;
  final double max;

  @override
  State<ModernOpacitySlider> createState() => _ModernOpacitySliderState();
}

final class _ModernOpacitySliderState extends State<ModernOpacitySlider> {
  static const Duration _morphDuration = Duration(milliseconds: 240);
  static const Curve _springCurve = AppAnimations.appleCurve;
  static const double _idleHeight = 14.0;
  static const double _activeHeight = 26.0;

  bool _isDragging = false;
  bool _hitEdgeHaptic = false;

  double get _normalized =>
      ((widget.value - widget.min) / (widget.max - widget.min)).clamp(0.0, 1.0);

  void _updateFromLocalX(double localX, double width) {
    if (width <= 0) return;
    final ratio = (localX / width).clamp(0.0, 1.0);
    final atEdge = ratio <= 0.001 || ratio >= 0.999;
    if (atEdge && !_hitEdgeHaptic) {
      HapticFeedback.lightImpact();
      _hitEdgeHaptic = true;
    } else if (!atEdge) {
      _hitEdgeHaptic = false;
    }
    final next = widget.min + ratio * (widget.max - widget.min);
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final normalized = _normalized;
    final percent = (widget.value.clamp(widget.min, widget.max) * 100).round();

    return LayoutBuilder(
      builder: (context, constraints) {
        final trackWidth = constraints.maxWidth;

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (details) {
            HapticFeedback.selectionClick();
            _updateFromLocalX(details.localPosition.dx, trackWidth);
          },
          onHorizontalDragStart: (details) {
            HapticFeedback.selectionClick();
            setState(() => _isDragging = true);
            _updateFromLocalX(details.localPosition.dx, trackWidth);
          },
          onHorizontalDragUpdate: (details) {
            _updateFromLocalX(details.localPosition.dx, trackWidth);
          },
          onHorizontalDragEnd: (_) => setState(() => _isDragging = false),
          onHorizontalDragCancel: () => setState(() => _isDragging = false),
          child: SizedBox(
            height: 36,
            child: Center(
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(end: normalized),
                duration: _isDragging
                    ? Duration.zero
                    : const Duration(milliseconds: 220),
                curve: _springCurve,
                builder: (context, animatedRatio, _) {
                  return TweenAnimationBuilder<double>(
                    tween: Tween<double>(end: _isDragging ? 1.0 : 0.0),
                    duration: _morphDuration,
                    curve: _springCurve,
                    builder: (context, dragT, _) {
                      final height =
                          ui.lerpDouble(_idleHeight, _activeHeight, dragT) ??
                              _idleHeight;
                      final minFill = height;
                      final fillWidth = (minFill +
                              animatedRatio *
                                  (trackWidth - minFill).clamp(0.0, trackWidth))
                          .clamp(minFill, trackWidth);
                      final showPercentInside = fillWidth > 68 && dragT > 0.2;

                      return ClipRRect(
                        borderRadius: BorderRadius.circular(
                          AppDimensions.pillRadius,
                        ),
                        child: Container(
                          width: trackWidth,
                          height: height,
                          color: Color.lerp(
                            const Color(0x1C0A0D14),
                            const Color(0x290A0D14),
                            dragT,
                          ),
                          child: Stack(
                            alignment: Alignment.centerLeft,
                            children: <Widget>[
                              Container(
                                width: fillWidth,
                                height: height,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(
                                    AppDimensions.pillRadius,
                                  ),
                                  gradient: const LinearGradient(
                                    colors: <Color>[
                                      AppColors.deepMidnightBlue,
                                      AppColors.electricCobalt,
                                    ],
                                  ),
                                ),
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: Padding(
                                    padding: EdgeInsets.only(
                                      right: ui.lerpDouble(5, 8, dragT) ?? 5,
                                    ),
                                    child: Container(
                                      width: ui.lerpDouble(3.5, 4.0, dragT),
                                      height: ui.lerpDouble(6.0, 12.0, dragT),
                                      decoration: BoxDecoration(
                                        color: AppColors.pureWhite.withAlpha(
                                          ui.lerpDouble(185, 240, dragT)
                                                  ?.round() ??
                                              200,
                                        ),
                                        borderRadius: BorderRadius.circular(99),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              if (dragT > 0.05)
                                Positioned(
                                  left: showPercentInside
                                      ? 10
                                      : fillWidth + 8,
                                  child: IgnorePointer(
                                    child: Opacity(
                                      opacity: dragT,
                                      child: Text(
                                        '$percent %',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          fontFeatures: const <FontFeature>[
                                            FontFeature.tabularFigures(),
                                          ],
                                          color: showPercentInside
                                              ? AppColors.pureWhite
                                              : AppColors.deepMidnightBlue,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}
