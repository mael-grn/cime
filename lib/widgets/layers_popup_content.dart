import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/map_state_controller.dart';
import 'package:cime/controllers/snow_controller.dart';
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_typography.dart';
import 'package:cime/enums/layer_type.dart';
import 'package:cime/enums/slope_threshold.dart';
import 'package:cime/widgets/cime_close_button.dart';
import 'package:cime/widgets/cime_segmented_control.dart';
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
    required this.onToggleRisk,
    required this.onClose,
  });

  final MapStateController mapController;
  final SnowController snowController;
  final VoidCallback onToggleSnow;
  final VoidCallback onToggleRisk;
  final VoidCallback onClose;

  static const Duration _animDuration = Duration(milliseconds: 240);
  static const Curve _animCurve = AppAnimations.appleCurve;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[mapController, snowController]),
      builder: (context, _) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final titleColor = isDark ? AppColors.snowWhite : AppColors.inkBlack;
        final slopesOn = mapController.slopesLayer.isVisible;
        final snowOn = snowController.isVisible;
        final riskOn = snowController.isRiskVisible;

        return Stack(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.only(right: 46),
                    child: Text(
                      'Couches',
                      style: AppTypography.sectionTitle.copyWith(
                        color: titleColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
              CimeSegmentedControl<LayerType>(
                options: <CimeSegmentOption<LayerType>>[
                  CimeSegmentOption<LayerType>(
                    value: LayerType.planIgn,
                    label: LayerType.planIgn.label,
                  ),
                  CimeSegmentOption<LayerType>(
                    value: LayerType.ortho,
                    label: LayerType.ortho.label,
                  ),
                ],
                selected: mapController.baseLayer,
                onSelected: mapController.setBaseLayer,
              ),
              const SizedBox(height: 22),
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
              const SizedBox(height: 18),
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
              const SizedBox(height: 18),
              _LayerToggleRow(
                label: 'Zones à risque',
                value: riskOn,
                onChanged: (_) => onToggleRisk(),
              ),
              AnimatedSize(
                duration: _animDuration,
                curve: _animCurve,
                alignment: Alignment.topCenter,
                child: riskOn
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          ModernOpacitySlider(
                            value: snowController.riskOpacity,
                            onChanged: snowController.setRiskOpacity,
                          ),
                          const _RiskLegendRow(),
                          const SizedBox(height: 4),
                        ],
                      )
                    : const SizedBox.shrink(),
              ),
              const SizedBox(height: 18),
              _LayerToggleRow(
                label: 'Traces hivernales',
                value: mapController.winterRoutesLayer.isVisible,
                onChanged: (_) => mapController.toggleWinterRoutes(),
              ),
              const SizedBox(height: 18),
              _LayerToggleRow(
                label: 'Stations & pistes',
                value: mapController.skiResortsLayer.isVisible,
                onChanged: (_) => mapController.toggleSkiResorts(),
              ),
              AnimatedSize(
                duration: _animDuration,
                curve: _animCurve,
                alignment: Alignment.topCenter,
                child: mapController.skiResortsLayer.isVisible
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: ModernOpacitySlider(
                              value: mapController.skiResortsLayer.opacity,
                              onChanged: mapController.setSkiResortsOpacity,
                            ),
                          ),
                        ],
                      )
                    : const SizedBox.shrink(),
              ),
              const SizedBox(height: 18),
              Center(
                child: Text(
                  mapController.skiResortsLayer.isVisible
                      ? '${IgnConfig.attribution} · © OpenStreetMap'
                      : IgnConfig.attribution,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    color: isDark
                        ? AppColors.snowWhite.withAlpha(0x99)
                        : AppColors.inkBlack.withAlpha(0x99),
                  ),
                ),
              ),
            ],
          ),
            ),
            Positioned(
              top: CimeCloseButton.cornerInset,
              right: CimeCloseButton.cornerInset,
              child: CimeCloseButton(onTap: onClose),
            ),
          ],
        );
      },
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            label,
            style: AppTypography.listTitle.copyWith(
              color: isDark ? AppColors.snowWhite : AppColors.inkBlack,
            ),
          ),
        ),
        ModernToggle(value: value, onChanged: onChanged),
      ],
    );
  }
}

final class _RiskLegendRow extends StatelessWidget {
  const _RiskLegendRow();

  static const List<({Color color, String label})> _items =
      <({Color color, String label})>[
    (color: AppColors.slope30, label: 'Modéré'),
    (color: AppColors.slope35, label: 'Marqué'),
    (color: AppColors.slope40, label: 'Fort'),
    (color: AppColors.slope45, label: 'Extrême'),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (final item in _items) ...<Widget>[
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: item.color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            item.label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: isDark ? AppColors.snowWhite : AppColors.inkBlack,
            ),
          ),
          const SizedBox(width: 10),
        ],
      ],
    );
  }
}

final class _SlopesLegendRow extends StatelessWidget {
  const _SlopesLegendRow();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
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
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: isDark ? AppColors.snowWhite : AppColors.inkBlack,
            ),
          ),
          const SizedBox(width: 10),
        ],
      ],
    );
  }
}
