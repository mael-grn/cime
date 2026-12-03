/// Modes d'échantillonnage GPS pour optimiser la batterie en montagne.
enum GpsAccuracyMode {
  eco(label: 'Éco', distanceFilterMeters: 25),
  balanced(label: 'Équilibré', distanceFilterMeters: 10),
  high(label: 'Précis', distanceFilterMeters: 3);

  const GpsAccuracyMode({
    required this.label,
    required this.distanceFilterMeters,
  });

  final String label;
  final int distanceFilterMeters;
}
