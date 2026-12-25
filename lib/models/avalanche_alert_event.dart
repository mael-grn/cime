import 'package:cime/utils/freeride_risk_utils.dart';
import 'package:cime/utils/geo_utils.dart';

/// Événement immuable émis lors de l'entrée dans une zone de risque avalanche
/// estimé 4/5 (Fort) ou 5/5 (Extrême) pendant une activité en cours.
final class AvalancheAlertEvent {
  const AvalancheAlertEvent({
    required this.riskLevel,
    required this.slopeDeg,
    required this.aspectDeg,
    required this.elevationM,
    required this.massifName,
    required this.beraRisk,
    required this.triggeredAt,
  });

  /// Niveau issu de `AvalancheRiskUtils.riskLevel` : 3 = Fort (4/5), 4 = Extrême (5/5).
  final int riskLevel;
  final double slopeDeg;
  final double aspectDeg;
  final double elevationM;
  final String massifName;
  final int beraRisk;
  final DateTime triggeredAt;

  /// Niveau sur l'échelle européenne 1–5 (4 = Fort, 5 = Extrême).
  int get estimatedScale => (riskLevel + 1).clamp(1, 5);

  /// `true` lorsque le risque estimé atteint le palier maximal (5/5 Extrême).
  bool get isExtreme => riskLevel >= 4;

  String get aspectCardinal => FreerideRiskUtils.aspectToCardinal(aspectDeg);

  String get title => isExtreme
      ? 'Zone avalanche · Risque 5/5'
      : 'Zone avalanche · Risque 4/5';

  String get metricsSummary =>
      'Pente ${slopeDeg.round()}° · $aspectCardinal · ${GeoUtils.formatElevation(elevationM)}';

  String get alertMessage => isExtreme
      ? 'Vous entrez dans une zone de risque extrême selon le BERA. Dégagez la pente dès que possible et vérifiez votre itinéraire.'
      : 'Vous entrez dans une zone exposée selon le BERA. Évaluez le terrain, espacez-vous et adaptez votre itinéraire.';

  String get notificationBody {
    final sector = massifName.isNotEmpty ? ' · $massifName' : '';
    return '$metricsSummary (BERA $beraRisk/5$sector)';
  }
}
