/// Palettes d'accentuation disponibles dans Cime (adaptées clair et sombre).
enum AppColorPalette {
  glacier('Glacier'),
  granit('Granit'),
  sauge('Sauge'),
  alpenglow('Alpenglow'),
  ocre('Ocre'),
  materialYou('Material You');

  const AppColorPalette(this.label);

  final String label;
}
