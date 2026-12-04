import 'dart:ui';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/map_state_controller.dart';
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/enums/layer_type.dart';
import 'package:cime/enums/slope_threshold.dart';
import 'package:cime/widgets/fill_toggle_pill.dart';

/// Pilule flottante des couches 1-clic + légende intégrée.
/// Maintenir "Pentes" transforme toute la pilule en slider d'opacité animé.
final class FloatingLayersDock extends StatefulWidget {
  const FloatingLayersDock({
    super.key,
    required this.controller,
    required this.isHidden,
  });

  final MapStateController controller;
  final bool isHidden;

  @override
  State<FloatingLayersDock> createState() => _FloatingLayersDockState();
}

final class _FloatingLayersDockState extends State<FloatingLayersDock> {
  static const Duration _duration = Duration(milliseconds: 300);
  static const Curve _curve = Cubic(0.22, 1.0, 0.36, 1.0);

  bool _isSliderMode = false;

  @override
  void didUpdateWidget(covariant FloatingLayersDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isHidden && _isSliderMode) {
      _isSliderMode = false;
    }
  }

  void _openSlopeSlider() {
    HapticFeedback.mediumImpact();
    if (!widget.controller.slopesLayer.isVisible) {
      widget.controller.toggleSlopes();
    }
    setState(() => _isSliderMode = true);
  }

  void _closeSlopeSlider() {
    HapticFeedback.selectionClick();
    setState(() => _isSliderMode = false);
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;

    return IgnorePointer(
      ignoring: widget.isHidden,
      child: AnimatedOpacity(
        opacity: widget.isHidden ? 0.0 : 1.0,
        duration: _duration,
        curve: _curve,
        child: AnimatedSlide(
          offset: widget.isHidden ? const Offset(0, 0.25) : Offset.zero,
          duration: _duration,
          curve: _curve,
          child: AnimatedScale(
            scale: widget.isHidden ? 0.94 : 1.0,
            duration: _duration,
            curve: _curve,
            child: ListenableBuilder(
              listenable: controller,
              builder: (context, _) {
                final slopesOn = controller.slopesLayer.isVisible;

                return ClipRRect(
                  borderRadius: BorderRadius.circular(26),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                    child: AnimatedContainer(
                      duration: _duration,
                      curve: _curve,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0x9EFFFFFF),
                        borderRadius: BorderRadius.circular(26),
                      ),
                      child: AnimatedSize(
                        duration: _duration,
                        curve: _curve,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            AnimatedSwitcher(
                              duration: _duration,
                              switchInCurve: _curve,
                              switchOutCurve: Curves.easeIn,
                              transitionBuilder: (child, animation) {
                                return FadeTransition(
                                  opacity: animation,
                                  child: ScaleTransition(
                                    scale: Tween<double>(begin: 0.94, end: 1.0)
                                        .animate(animation),
                                    child: child,
                                  ),
                                );
                              },
                              child: _isSliderMode
                                  ? _buildOpacitySlider(controller)
                                  : _buildFilterPills(controller),
                            ),
                            _buildLegendRow(slopesOn),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterPills(MapStateController controller) {
    final isSatActive = controller.baseLayer == LayerType.ortho;

    return SingleChildScrollView(
      key: const ValueKey<String>('filters_mode'),
      scrollDirection: Axis.horizontal,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          FillTogglePill(
            icon: Icons.satellite_alt_rounded,
            label: 'Sat',
            isActive: isSatActive,
            onTap: () {
              HapticFeedback.selectionClick();
              controller.setBaseLayer(
                isSatActive ? LayerType.planIgn : LayerType.ortho,
              );
            },
          ),
          const SizedBox(width: 4),
          FillTogglePill(
            icon: Icons.terrain_rounded,
            label: 'Pentes',
            isActive: controller.slopesLayer.isVisible,
            onTap: () {
              HapticFeedback.selectionClick();
              controller.toggleSlopes();
            },
            onLongPress: _openSlopeSlider,
          ),
          const SizedBox(width: 4),
          FillTogglePill(
            icon: Icons.downhill_skiing_rounded,
            label: 'Traces',
            isActive: controller.winterRoutesLayer.isVisible,
            onTap: () {
              HapticFeedback.selectionClick();
              controller.toggleWinterRoutes();
            },
          ),
          const SizedBox(width: 4),
          FillTogglePill(
            icon: Icons.cloud_off_rounded,
            label: 'Offline',
            isActive: controller.offlineOnly,
            onTap: () {
              HapticFeedback.selectionClick();
              controller.setOfflineOnly(!controller.offlineOnly);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildOpacitySlider(MapStateController controller) {
    final pct = (controller.slopesLayer.opacity * 100).round();

    return SizedBox(
      key: const ValueKey<String>('slider_mode'),
      height: 44,
      child: Row(
        children: <Widget>[
          const SizedBox(width: 8),
          const Icon(
            Icons.terrain_rounded,
            size: 18,
            color: AppColors.inkBlack,
          ),
          const SizedBox(width: 6),
          Text(
            '$pct%',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.inkBlack,
            ),
          ),
          Expanded(
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 8,
                activeTrackColor: AppColors.inkBlack,
                inactiveTrackColor: const Color(0x2E0A0D14),
                thumbColor: AppColors.inkBlack,
                overlayColor: const Color(0x1F0A0D14),
                thumbShape: const RoundSliderThumbShape(
                  enabledThumbRadius: 9,
                  elevation: 0,
                  pressedElevation: 0,
                ),
              ),
              child: Slider(
                value: controller.slopesLayer.opacity.clamp(0.15, 0.90),
                min: 0.15,
                max: 0.90,
                onChanged: controller.setSlopesOpacity,
              ),
            ),
          ),
          GestureDetector(
            onTap: _closeSlopeSlider,
            behavior: HitTestBehavior.opaque,
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.inkBlack,
                borderRadius: BorderRadius.circular(AppDimensions.pillRadius),
              ),
              child: const Icon(
                Icons.check_rounded,
                size: 18,
                color: AppColors.pureWhite,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLegendRow(bool slopesOn) {
    return Padding(
      padding: const EdgeInsets.only(top: 7, bottom: 1, left: 8, right: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          AnimatedSize(
            duration: _duration,
            curve: _curve,
            alignment: Alignment.centerLeft,
            child: slopesOn
                ? AnimatedOpacity(
                    opacity: slopesOn ? 1.0 : 0.0,
                    duration: _duration,
                    curve: _curve,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        for (final t in SlopeThreshold.values) ...<Widget>[
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: t.color,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            t.label,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.inkBlack,
                            ),
                          ),
                          const SizedBox(width: 9),
                        ],
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          const Text(
            IgnConfig.attribution,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w500,
              color: Color(0x990A0D14),
            ),
          ),
        ],
      ),
    );
  }
}
