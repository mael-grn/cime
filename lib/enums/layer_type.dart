import 'package:cime/core/config/ign_config.dart';

/// Couches cartographiques supportées (extensible à d'autres sources libres).
enum LayerType {
  planIgn(
    id: IgnConfig.planIgnLayer,
    label: 'Plan IGN',
    format: 'image/png',
    isOverlay: false,
  ),
  ortho(
    id: IgnConfig.orthoLayer,
    label: 'Satellite',
    format: 'image/jpeg',
    isOverlay: false,
  ),
  slopes(
    id: IgnConfig.slopesLayer,
    label: 'Pentes',
    format: 'image/png',
    isOverlay: true,
  ),
  winterRoutes(
    id: IgnConfig.winterRoutesLayer,
    label: 'Traces ski',
    format: 'image/png',
    isOverlay: true,
  ),
  skiResorts(
    id: IgnConfig.openSnowMapLayer,
    label: 'Stations & pistes',
    format: 'image/png',
    isOverlay: true,
  );

  const LayerType({
    required this.id,
    required this.label,
    required this.format,
    required this.isOverlay,
  });

  final String id;
  final String label;
  final String format;
  final bool isOverlay;
}
