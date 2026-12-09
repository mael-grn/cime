/// Mode d'affichage de la couche d'estimation d'enneigement.
enum SnowOverlayMode {
  depth(label: 'Hauteur'),
  quality(label: 'Qualité');

  const SnowOverlayMode({required this.label});

  final String label;

  SnowOverlayMode get toggled =>
      this == SnowOverlayMode.depth ? SnowOverlayMode.quality : SnowOverlayMode.depth;
}
