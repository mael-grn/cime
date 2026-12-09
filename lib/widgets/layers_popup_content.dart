import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/map_state_controller.dart';
import 'package:cime/controllers/snow_controller.dart';
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/core/theme/app_typography.dart';
import 'package:cime/enums/layer_type.dart';
import 'package:cime/enums/slope_threshold.dart';
import 'package:cime/widgets/modern_opacity_slider.dart';
import 'package:cime/widgets/modern_toggle.dart';
import 'package:cime/widgets/snow_legend_row.dart';

/// Contenu de la popup de couches (fond de carte, pentes + opacité/légende,
/// enneigement + opacité/légende, traces hivernales et attribution IGN).
final class LayersPopupContent extends StatelessWidget {
  const LayersPopupContent({
    super.key,
    required this.mapController,
    required this.snowController,
    required this.onToggleSnow,
    required this.onClose,
  });

  final MapStateController mapController;
  final SnowController snowController;
  final VoidCallback onToggleSnow;
  final VoidCallback onClose;

  static const Duration _animDuration = Duration(milliseconds: 240);
  static const Curve _animCurve = AppAnimations.appleCurve;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[mapController, snowController]),
      builder: (context, _) {
        final slopesOn = mapController.slopesLayer.isVisible;
        final snowOn = snowController.isVisible;

        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Text('Couches', style: AppTypography.sectionTitle),
                  const Spacer(),
                  GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      onClose();
                    },
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: Color(0x140A0D14),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: AppColors.inkBlack,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _BaseLayerSegmentedPill(
                selectedLayer: mapController.baseLayer,
                onSelect: (layer) {
                  HapticFeedback.selectionClick();
                  mapController.setBaseLayer(layer);
                },
              ),
              const SizedBox(height: 18),
              _LayerToggleRow(
                label: 'Pentes (30°–45°)',
                value: slopesOn,
                onChanged: (_) => mapController.toggleSlopes(),
              ),
              AnimatedSize(
                duration: _animDuration,
                curve: _animCurve,
                alignment: Alignment.topCenter,
                child: slopesOn
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          ModernOpacitySlider(
                            value: mapController.slopesLayer.opacity,
                            onChanged: mapController.setSlopesOpacity,
                          ),
                          const _SlopesLegendRow(),
                          const SizedBox(height: 4),
                        ],
                      )
                    : const SizedBox.shrink(),
              ),
              const SizedBox(height: 12),
              _LayerToggleRow(
                label: 'Neige',
                value: snowOn,
                onChanged: (_) => onToggleSnow(),
              ),
              AnimatedSize(
                duration: _animDuration,
                curve: _animCurve,
                alignment: Alignment.topCenter,
                child: snowOn
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          ModernOpacitySlider(
                            value: snowController.opacity,
                            onChanged: snowController.setOpacity,
                          ),
                          SnowLegendRow(
                            mode: snowController.mode,
                            isLoading: snowController.isLoading,
                            onToggleMode: snowController.toggleMode,
                          ),
                          const SizedBox(height: 4),
                        ],
                      )
                    : const SizedBox.shrink(),
              ),
              const SizedBox(height: 12),
              _LayerToggleRow(
                label: 'Traces hivernales',
                value: mapController.winterRoutesLayer.isVisible,
                onChanged: (_) => mapController.toggleWinterRoutes(),
              ),
              const SizedBox(height: 12),
              const Center(
                child: Text(
                  IgnConfig.attribution,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    color: Color(0x990A0D14),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

final class _BaseLayerSegmentedPill extends StatelessWidget {
  const _BaseLayerSegmentedPill({
    required this.selectedLayer,
    required this.onSelect,
  });

  final LayerType selectedLayer;
  final ValueChanged<LayerType> onSelect;

  static const Duration _duration = Duration(milliseconds: 280);
  static const Curve _curve = AppAnimations.appleCurve;

  @override
  Widget build(BuildContext context) {
    final isOrtho = selectedLayer == LayerType.ortho;

    return Container(
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0x140A0D14),
        borderRadius: BorderRadius.circular(AppDimensions.pillRadius),
      ),
      child: Stack(
        children: <Widget>[
          AnimatedAlign(
            duration: _duration,
            curve: _curve,
            alignment: isOrtho ? Alignment.centerRight : Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              heightFactor: 1.0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.deepMidnightBlue,
                  borderRadius: BorderRadius.circular(AppDimensions.pillRadius),
                ),
              ),
            ),
          ),
          Row(
            children: <Widget>[
              _SegmentOption(
                label: LayerType.planIgn.label,
                selected: !isOrtho,
                duration: _duration,
                curve: _curve,
                onTap: () => onSelect(LayerType.planIgn),
              ),
              _SegmentOption(
                label: LayerType.ortho.label,
                selected: isOrtho,
                duration: _duration,
                curve: _curve,
                onTap: () => onSelect(LayerType.ortho),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

final class _SegmentOption extends StatelessWidget {
  const _SegmentOption({
    required this.label,
    required this.selected,
    required this.duration,
    required this.curve,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Duration duration;
  final Curve curve;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Center(
          child: AnimatedDefaultTextStyle(
            duration: duration,
            curve: curve,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: selected ? AppColors.pureWhite : AppColors.inkBlack,
            ),
            child: Text(label),
          ),
        ),
      ),
    );
  }
}

final class _LayerToggleRow extends StatelessWidget {
  const _LayerToggleRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(child: Text(label, style: AppTypography.listTitle)),
        ModernToggle(value: value, onChanged: onChanged),
      ],
    );
  }
}

final class _SlopesLegendRow extends StatelessWidget {
  const _SlopesLegendRow();

  @override
  Widget build(BuildContext context) {
    return Row(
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
          const SizedBox(width: 10),
        ],
      ],
    );
  }
}
