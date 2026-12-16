import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/widgets/deep_blue_relief.dart';

/// Slider officiel Cîme :
/// - Trait guide moyennement épais (`10 px`) indiquant toute la course disponible
/// - Barre de progression « Pilule Relief XL » (`36 px`, `DeepBlueRelief`)
/// - Au glissement, le rond blanc (`14 × 14 px`) se soulève au-dessus du doigt
///   et se morphose en grande pilule horizontale (`72 × 48 px`) affichant le %.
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
  static const Duration _morphDuration = Duration(milliseconds: 240);
  static const Curve _curve = AppAnimations.appleCurve;
  static const double _barHeight = 36.0;
  static const double _guideHeight = 10.0;
  static const double _minBarWidth = 36.0;
  static const int _hapticSteps = 48;

  bool _isDragging = false;
  int _lastHapticStep = -1;

  double get _normalized =>
      ((widget.value - widget.min) / (widget.max - widget.min)).clamp(0.0, 1.0);

  void _updateFromLocalX(
    double localX,
    double width, {
    required bool progressiveHaptics,
  }) {
    if (width <= 0) return;
    final ratio = (localX / width).clamp(0.0, 1.0);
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
    final pillRadius = BorderRadius.circular(AppDimensions.pillRadius);
    final guideColor =
        isDark ? AppColors.darkDivider : AppColors.inkBlack.withAlpha(0x1A);

    return LayoutBuilder(
      builder: (context, constraints) {
        final trackWidth = constraints.maxWidth;

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (details) {
            final ratio = (details.localPosition.dx / trackWidth).clamp(0.0, 1.0);
            CimeHaptics.sliderTick(ratio);
            _updateFromLocalX(
              details.localPosition.dx,
              trackWidth,
              progressiveHaptics: false,
            );
          },
          onHorizontalDragStart: (details) {
            final ratio = (details.localPosition.dx / trackWidth).clamp(0.0, 1.0);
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
                  : const Duration(milliseconds: 220),
              curve: _curve,
              builder: (context, animatedRatio, _) {
                return TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: _isDragging ? 1.0 : 0.0),
                  duration: _morphDuration,
                  curve: _curve,
                  builder: (context, dragT, _) {
                    final fillWidth = (_minBarWidth +
                            animatedRatio *
                                (trackWidth - _minBarWidth)
                                    .clamp(0.0, trackWidth))
                        .clamp(_minBarWidth, trackWidth);

                    final handleW = ui.lerpDouble(14.0, 72.0, dragT) ?? 14.0;
                    final handleH = ui.lerpDouble(14.0, 48.0, dragT) ?? 14.0;
                    final liftY = ui.lerpDouble(0.0, -48.0, dragT) ?? 0.0;
                    final inset = ui.lerpDouble(18.0, 18.0, dragT) ?? 18.0;
                    final handleCenterX = (fillWidth - inset)
                        .clamp(handleW * 0.5, trackWidth - handleW * 0.5);
                    final handleLeft = handleCenterX - handleW * 0.5;
                    final shadowAlpha = (0x30 * dragT).round();
                    final borderAlpha = (0x45 * dragT).round();
                    final labelOpacity = ((dragT - 0.35) / 0.65).clamp(0.0, 1.0);

                    return Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.centerLeft,
                      children: <Widget>[
                        // 1. Trait guide moyennement épais indiquant toute la course
                        Container(
                          width: trackWidth,
                          height: _guideHeight,
                          decoration: BoxDecoration(
                            color: guideColor,
                            borderRadius: pillRadius,
                          ),
                        ),
                        // 2. Barre de progression Pilule Relief XL
                        Container(
                          width: fillWidth,
                          height: _barHeight,
                          decoration: DeepBlueRelief.decoration(
                            borderRadius: pillRadius,
                            withShadow: false,
                            isDark: isDark,
                          ),
                        ),
                        // 3. Rond blanc qui se soulève au-dessus du doigt et se
                        //    morphose en grande pilule affichant le pourcentage
                        Positioned(
                          left: handleLeft,
                          child: Transform.translate(
                            offset: Offset(0, liftY),
                            child: Container(
                              width: handleW,
                              height: handleH,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: AppColors.pureWhite.withAlpha(
                                  ui.lerpDouble(238, 255, dragT)?.round() ??
                                      240,
                                ),
                                borderRadius: pillRadius,
                                border: borderAlpha > 0
                                    ? Border.all(
                                        color: AppColors.primaryAccent(isDark)
                                            .withAlpha(borderAlpha),
                                        width: 1.3,
                                      )
                                    : null,
                                boxShadow: shadowAlpha > 0
                                    ? <BoxShadow>[
                                        BoxShadow(
                                          color: Colors.black
                                              .withAlpha(shadowAlpha),
                                          blurRadius: 12 * dragT,
                                          offset: Offset(0, 4 * dragT),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: labelOpacity > 0.01
                                  ? IgnorePointer(
                                      child: Opacity(
                                        opacity: labelOpacity,
                                        child: Text(
                                          labelText,
                                          maxLines: 1,
                                          style: const TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                            fontFeatures: <FontFeature>[
                                              FontFeature.tabularFigures(),
                                            ],
                                            color: AppColors.inkBlack,
                                          ),
                                        ),
                                      ),
                                    )
                                  : null,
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
