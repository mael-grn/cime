import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/map_state_controller.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/core/theme/app_typography.dart';
import 'package:cime/enums/layer_type.dart';

/// Bottom sheet minimaliste de sélection des couches IGN et opacité des pentes.
final class LayerSelectorSheet extends StatelessWidget {
  const LayerSelectorSheet({
    super.key,
    required this.controller,
  });

  final MapStateController controller;

  static Future<void> show(
    BuildContext context, {
    required MapStateController controller,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.pureWhite,
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppDimensions.sheetTopRadius),
        ),
      ),
      builder: (_) => LayerSelectorSheet(controller: controller),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppDimensions.screenMargin,
              24,
              AppDimensions.screenMargin,
              24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text('Couches', style: AppTypography.sectionTitle),
                const SizedBox(height: 20),
                Row(
                  children: <Widget>[
                    _BaseLayerOption(
                      label: LayerType.planIgn.label,
                      selected: controller.baseLayer == LayerType.planIgn,
                      onTap: () => controller.setBaseLayer(LayerType.planIgn),
                    ),
                    const SizedBox(width: 10),
                    _BaseLayerOption(
                      label: LayerType.ortho.label,
                      selected: controller.baseLayer == LayerType.ortho,
                      onTap: () => controller.setBaseLayer(LayerType.ortho),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                _ToggleRow(
                  label: 'Pentes (30°–45°)',
                  value: controller.slopesLayer.isVisible,
                  onChanged: (_) => controller.toggleSlopes(),
                ),
                if (controller.slopesLayer.isVisible) ...<Widget>[
                  Slider(
                    value: controller.slopesLayer.opacity,
                    min: 0.15,
                    max: 0.9,
                    activeColor: AppColors.inkBlack,
                    inactiveColor: AppColors.iconContainerLight,
                    onChanged: controller.setSlopesOpacity,
                  ),
                ],
                const SizedBox(height: 8),
                _ToggleRow(
                  label: 'Traces hivernales',
                  value: controller.winterRoutesLayer.isVisible,
                  onChanged: (_) => controller.toggleWinterRoutes(),
                ),
                const SizedBox(height: 8),
                _ToggleRow(
                  label: 'Mode hors-ligne strict',
                  value: controller.offlineOnly,
                  onChanged: controller.setOfflineOnly,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

final class _BaseLayerOption extends StatelessWidget {
  const _BaseLayerOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppColors.inkBlack : AppColors.iconContainerLight,
            borderRadius: BorderRadius.circular(AppDimensions.pillRadius),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: selected ? AppColors.pureWhite : AppColors.inkBlack,
            ),
          ),
        ),
      ),
    );
  }
}

final class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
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
        Switch.adaptive(
          value: value,
          activeTrackColor: AppColors.inkBlack,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
