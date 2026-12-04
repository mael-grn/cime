import 'dart:async';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/map_state_controller.dart';
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/enums/layer_type.dart';
import 'package:cime/enums/slope_threshold.dart';
import 'package:cime/widgets/fill_toggle_pill.dart';
import 'package:cime/widgets/fluid_slope_slider.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';

/// Pilule flottante des couches 1-clic + légende intégrée.
/// Maintenir ou glisser "Pentes" transforme la pilule en slider fluide verrouillé sous le doigt.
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
  static const Duration _duration = Duration(milliseconds: 280);
  static const Curve _curve = Cubic(0.22, 1.0, 0.36, 1.0);
  static const double _minOpacity = 0.15;
  static const double _maxOpacity = 0.95;
  static const double _sliderHeight = 44.0;
  static const double _dockPadding = 8.0;

  final GlobalKey _dockKey = GlobalKey();
  Timer? _motionDecayTimer;
  bool _isSliding = false;
  double _motionIntensity = 0.0;
  double _wavePhase = 0.0;

  @override
  void dispose() {
    _motionDecayTimer?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant FloatingLayersDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isHidden && _isSliding) {
      _isSliding = false;
      _motionIntensity = 0.0;
    }
  }

  /// Convertit exactement `globalDx` du doigt en valeur normalisée [0..1]
  /// de sorte que le centre du bouton soit toujours exactement sous le doigt.
  void _syncToFingerGlobalDx(double globalDx) {
    final box = _dockKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || box.size.width <= _dockPadding * 2 + _sliderHeight) {
      return;
    }

    final localX = box.globalToLocal(Offset(globalDx, 0)).dx - _dockPadding;
    final trackWidth = box.size.width - (_dockPadding * 2);
    const radius = _sliderHeight / 2;
    final travel = trackWidth - _sliderHeight;
    final normalized = ((localX - radius) / travel).clamp(0.0, 1.0);
    final nextOpacity = _minOpacity + normalized * (_maxOpacity - _minOpacity);

    widget.controller.setSlopesOpacity(nextOpacity);
    setState(() {
      _motionIntensity = 1.0;
      _wavePhase += 0.32;
    });

    _motionDecayTimer?.cancel();
    _motionDecayTimer = Timer(const Duration(milliseconds: 140), () {
      if (mounted && _isSliding) {
        setState(() => _motionIntensity = 0.0);
      }
    });
  }

  void _beginSlide(double globalDx) {
    HapticFeedback.mediumImpact();
    if (!widget.controller.slopesLayer.isVisible) {
      widget.controller.toggleSlopes();
    }
    setState(() {
      _isSliding = true;
      _motionIntensity = 1.0;
    });
    _syncToFingerGlobalDx(globalDx);
  }

  void _endSlide() {
    if (!_isSliding) return;
    _motionDecayTimer?.cancel();
    HapticFeedback.lightImpact();
    setState(() {
      _isSliding = false;
      _motionIntensity = 0.0;
    });
  }

  double _normalizedValue(double opacity) {
    return ((opacity - _minOpacity) / (_maxOpacity - _minOpacity))
        .clamp(0.0, 1.0);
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
                final normalized = _normalizedValue(
                  controller.slopesLayer.opacity,
                );

                return FrostedGlassSurface(
                  borderRadius: BorderRadius.circular(
                    _isSliding ? AppDimensions.pillRadius : 26,
                  ),
                  child: AnimatedContainer(
                    key: _dockKey,
                    duration: _duration,
                    curve: _curve,
                    padding: const EdgeInsets.all(_dockPadding),
                    child: AnimatedSize(
                      duration: _duration,
                      curve: _curve,
                      alignment: Alignment.bottomCenter,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          SizedBox(
                            height: _sliderHeight,
                            child: Stack(
                              alignment: Alignment.center,
                              children: <Widget>[
                                AnimatedOpacity(
                                  opacity: _isSliding ? 0.0 : 1.0,
                                  duration: const Duration(milliseconds: 180),
                                  curve: _curve,
                                  child: AnimatedScale(
                                    scale: _isSliding ? 0.94 : 1.0,
                                    duration: _duration,
                                    curve: _curve,
                                    child: _buildFilterPills(controller),
                                  ),
                                ),
                                Positioned.fill(
                                  child: IgnorePointer(
                                    child: AnimatedOpacity(
                                      opacity: _isSliding ? 1.0 : 0.0,
                                      duration:
                                          const Duration(milliseconds: 220),
                                      curve: _curve,
                                      child: TweenAnimationBuilder<double>(
                                        tween: Tween<double>(
                                          end: _motionIntensity,
                                        ),
                                        duration:
                                            const Duration(milliseconds: 260),
                                        curve: Curves.easeOut,
                                        builder: (context, smoothMotion, _) {
                                          return FluidSlopeSlider(
                                            value: normalized,
                                            motionIntensity: smoothMotion,
                                            phase: _wavePhase,
                                          );
                                        },
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          AnimatedSize(
                            duration: _duration,
                            curve: _curve,
                            child: _isSliding
                                ? const SizedBox.shrink()
                                : _buildLegendRow(slopesOn),
                          ),
                        ],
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

    return FittedBox(
      fit: BoxFit.scaleDown,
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
            onLongPressStart: (d) => _beginSlide(d.globalPosition.dx),
            onLongPressMoveUpdate: (d) =>
                _syncToFingerGlobalDx(d.globalPosition.dx),
            onLongPressEnd: (_) => _endSlide(),
            onHorizontalDragStart: (d) => _beginSlide(d.globalPosition.dx),
            onHorizontalDragUpdate: (d) =>
                _syncToFingerGlobalDx(d.globalPosition.dx),
            onHorizontalDragEnd: (_) => _endSlide(),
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
