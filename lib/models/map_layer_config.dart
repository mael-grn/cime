import 'package:cime/enums/layer_type.dart';

/// Configuration immuable d'une couche cartographique.
final class MapLayerConfig {
  const MapLayerConfig({
    required this.type,
    required this.isVisible,
    this.opacity = 1.0,
  });

  final LayerType type;
  final bool isVisible;
  final double opacity;

  MapLayerConfig copyWith({
    bool? isVisible,
    double? opacity,
  }) {
    return MapLayerConfig(
      type: type,
      isVisible: isVisible ?? this.isVisible,
      opacity: (opacity ?? this.opacity).clamp(0.0, 1.0),
    );
  }
}
