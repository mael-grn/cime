import 'dart:math' as math;

/// Définition d'un massif BERA Météo-France (DPBRA v1).
final class BeraMassif {
  const BeraMassif({
    required this.id,
    required this.name,
    required this.lat,
    required this.lng,
  });

  final int id;
  final String name;
  final double lat;
  final double lng;
}

/// Définition d'une balise Nivôse / station d'altitude Météo-France (DPObs v2).
final class NivoseStation {
  const NivoseStation({
    required this.id,
    required this.name,
    required this.elevationM,
    required this.lat,
    required this.lng,
  });

  final String id;
  final String name;
  final double elevationM;
  final double lat;
  final double lng;
}

/// Configuration des API publiques Météo-France (DPBRA v1 & DPObs v2).
/// Les clés sont injectées au build via `--dart-define-from-file=.env` (jamais versionnées).
abstract final class MeteoFranceConfig {
  static const String dpbraBaseUrl =
      'https://public-api.meteofrance.fr/public/DPBRA/v1';
  static const String dpobsBaseUrl =
      'https://public-api.meteofrance.fr/public/DPObs/v2';

  static const String dpbraApiKey = String.fromEnvironment(
    'METEOFRANCE_DPBRA_API_KEY',
  );
  static const String dpobsApiKey = String.fromEnvironment(
    'METEOFRANCE_DPOBS_API_KEY',
  );

  static const Duration requestTimeout = Duration(seconds: 12);
  static const Duration beraFreshness = Duration(hours: 6);
  static const Duration nivoseFreshness = Duration(hours: 2);

  static bool get hasDpbraKey => dpbraApiKey.isNotEmpty;
  static bool get hasDpobsKey => dpobsApiKey.isNotEmpty;

  /// Massifs officiels des Alpes françaises (identifiants Météo-France DPBRA).
  static const List<BeraMassif> massifs = <BeraMassif>[
    BeraMassif(id: 1, name: 'Chablais', lat: 46.23, lng: 6.72),
    BeraMassif(id: 2, name: 'Aravis', lat: 45.92, lng: 6.48),
    BeraMassif(id: 3, name: 'Mont-Blanc', lat: 45.87, lng: 6.87),
    BeraMassif(id: 4, name: 'Bauges', lat: 45.67, lng: 6.18),
    BeraMassif(id: 5, name: 'Beaufortain', lat: 45.70, lng: 6.62),
    BeraMassif(id: 6, name: 'Haute-Tarentaise', lat: 45.55, lng: 6.95),
    BeraMassif(id: 7, name: 'Chartreuse', lat: 45.35, lng: 5.83),
    BeraMassif(id: 8, name: 'Belledonne', lat: 45.25, lng: 6.08),
    BeraMassif(id: 9, name: 'Maurienne', lat: 45.25, lng: 6.45),
    BeraMassif(id: 10, name: 'Vanoise', lat: 45.38, lng: 6.75),
    BeraMassif(id: 11, name: 'Haute-Maurienne', lat: 45.28, lng: 7.02),
    BeraMassif(id: 12, name: 'Grandes-Rousses', lat: 45.13, lng: 6.13),
    BeraMassif(id: 13, name: 'Thabor', lat: 45.10, lng: 6.57),
    BeraMassif(id: 14, name: 'Vercors', lat: 44.97, lng: 5.53),
    BeraMassif(id: 15, name: 'Oisans', lat: 44.96, lng: 6.23),
    BeraMassif(id: 16, name: 'Pelvoux', lat: 44.87, lng: 6.43),
    BeraMassif(id: 17, name: 'Queyras', lat: 44.75, lng: 6.83),
    BeraMassif(id: 18, name: 'Dévoluy', lat: 44.68, lng: 5.93),
    BeraMassif(id: 19, name: 'Champsaur', lat: 44.70, lng: 6.22),
    BeraMassif(id: 20, name: 'Embrunais-Parpaillon', lat: 44.52, lng: 6.60),
    BeraMassif(id: 21, name: 'Ubaye', lat: 44.40, lng: 6.77),
    BeraMassif(id: 22, name: 'Haut-Var / Haut-Verdon', lat: 44.20, lng: 6.67),
    BeraMassif(id: 23, name: 'Mercantour', lat: 44.15, lng: 7.22),
  ];

  /// Balises Nivôse principales des Alpes françaises (DPObs v2).
  static const List<NivoseStation> nivoseStations = <NivoseStation>[
    NivoseStation(id: '74085402', name: 'Aiguilles Rouges', elevationM: 2330, lat: 45.98, lng: 6.89),
    NivoseStation(id: '73054402', name: 'Grande Parei', elevationM: 2240, lat: 45.62, lng: 6.66),
    NivoseStation(id: '73290401', name: 'Bellecôte', elevationM: 3000, lat: 45.49, lng: 6.77),
    NivoseStation(id: '73304401', name: 'Bonneval-sur-Arc', elevationM: 2740, lat: 45.38, lng: 7.05),
    NivoseStation(id: '38191401', name: 'Aigleton (Belledonne)', elevationM: 2240, lat: 45.23, lng: 6.02),
    NivoseStation(id: '38462401', name: 'La Meije (Oisans)', elevationM: 3100, lat: 45.01, lng: 6.25),
    NivoseStation(id: '05101401', name: 'Les Écrins', elevationM: 2940, lat: 44.91, lng: 6.38),
    NivoseStation(id: '05132401', name: 'Col Agnel (Queyras)', elevationM: 2630, lat: 44.68, lng: 6.98),
    NivoseStation(id: '05103401', name: 'Orcières', elevationM: 2280, lat: 44.71, lng: 6.33),
    NivoseStation(id: '04118401', name: 'Parpaillon (Ubaye)', elevationM: 2550, lat: 44.49, lng: 6.65),
    NivoseStation(id: '06150401', name: 'Millefonts (Mercantour)', elevationM: 2430, lat: 44.11, lng: 7.19),
  ];

  /// Retourne le massif BERA le plus proche (ou `null` si > 55 km hors massif).
  static BeraMassif? nearestMassif(double lat, double lng) {
    BeraMassif? best;
    var bestKm = double.infinity;
    for (final m in massifs) {
      final km = _approxKm(lat, lng, m.lat, m.lng);
      if (km < bestKm) {
        bestKm = km;
        best = m;
      }
    }
    return bestKm <= 55.0 ? best : null;
  }

  /// Retourne jusqu'à [limit] balises Nivôse dans un rayon de [maxKm] km.
  static List<NivoseStation> nearestNivoses(
    double lat,
    double lng, {
    double maxKm = 50.0,
    int limit = 3,
  }) {
    final scored = <(NivoseStation, double)>[];
    for (final s in nivoseStations) {
      final km = _approxKm(lat, lng, s.lat, s.lng);
      if (km <= maxKm) scored.add((s, km));
    }
    scored.sort((a, b) => a.$2.compareTo(b.$2));
    return scored.take(limit).map((e) => e.$1).toList(growable: false);
  }

  static double _approxKm(double lat1, double lng1, double lat2, double lng2) {
    final dLat = (lat2 - lat1) * 111.0;
    final dLng = (lng2 - lng1) * 111.0 * math.cos(lat1 * math.pi / 180.0);
    return math.sqrt(dLat * dLat + dLng * dLng);
  }
}
