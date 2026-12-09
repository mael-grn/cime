import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/map_state_controller.dart';
import 'package:cime/controllers/snow_controller.dart';
import 'package:cime/dialogs/cime_bottom_sheet.dart';
import 'package:cime/widgets/layers_popup_content.dart';

/// Popup officielle de sélection des couches IGN, pentes, enneigement et traces,
/// ouvrable en glissement classique ou en morphisme depuis le bouton rond de la barre de nav.
final class LayerSelectorSheet extends StatelessWidget {
  const LayerSelectorSheet({
    super.key,
    required this.mapController,
    required this.snowController,
    required this.onToggleSnow,
  });

  final MapStateController mapController;
  final SnowController snowController;
  final VoidCallback onToggleSnow;

  static Future<void> show(
    BuildContext context, {
    required MapStateController mapController,
    required SnowController snowController,
    required VoidCallback onToggleSnow,
    Rect? morphFromRect,
  }) {
    return CimeBottomSheet.show<void>(
      context,
      morphFromRect: morphFromRect,
      morphOriginIcon: morphFromRect != null ? Icons.layers_rounded : null,
      builder: (dialogContext) => LayerSelectorSheet(
        mapController: mapController,
        snowController: snowController,
        onToggleSnow: onToggleSnow,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayersPopupContent(
      mapController: mapController,
      snowController: snowController,
      onToggleSnow: onToggleSnow,
      onClose: () => Navigator.of(context).maybePop(),
    );
  }
}
