/// Système d'unités utilisé pour afficher distances, altitudes et vitesses.
enum UnitSystem {
  metric(label: 'Métrique', shortLabel: 'km, m'),
  imperial(label: 'Impérial', shortLabel: 'mi, ft');

  const UnitSystem({
    required this.label,
    required this.shortLabel,
  });

  final String label;
  final String shortLabel;
}
