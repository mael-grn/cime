import 'package:material_ui/material_ui.dart';

/// Les 10 méthodes de sélection de zone hors-ligne présentées sur la page dédiée.
enum OfflineSelectionMode {
  massif(
    shortLabel: 'Massif',
    title: 'Par massif',
    subtitle: 'Découpage aligné sur les massifs BERA Météo-France.',
    icon: Icons.terrain_rounded,
  ),
  rectangle(
    shortLabel: 'Cadre',
    title: 'Rectangle redimensionnable',
    subtitle: 'Glisse les poignées pour ajuster la zone au km² près.',
    icon: Icons.crop_free_rounded,
  ),
  viewport(
    shortLabel: 'Cette vue',
    title: 'Cadre de l’écran',
    subtitle: 'Cadre simplement la carte et télécharge exactement la vue.',
    icon: Icons.center_focus_strong_rounded,
  ),
  lasso(
    shortLabel: 'Lasso',
    title: 'Tracé libre',
    subtitle: 'Entoure au doigt uniquement le vallon ou la face souhaitée.',
    icon: Icons.gesture_rounded,
  ),
  corridor(
    shortLabel: 'Corridor',
    title: 'Corridor GPX',
    subtitle: 'Télécharge uniquement une marge autour d’un itinéraire.',
    icon: Icons.route_rounded,
  ),
  radius(
    shortLabel: 'Rayon',
    title: 'Rayon autour d’un point',
    subtitle: 'Règle un rayon en km autour de ta position ou d’un refuge.',
    icon: Icons.radar_rounded,
  ),
  resort(
    shortLabel: 'Station',
    title: 'Par station',
    subtitle: '1 tap pour couvrir tout le domaine skiable + marge hors-piste.',
    icon: Icons.downhill_skiing_rounded,
  ),
  assistant(
    shortLabel: 'Assistant',
    title: 'Assistant 2 étapes',
    subtitle: 'Choisis ton objectif puis ton niveau de détail.',
    icon: Icons.auto_awesome_rounded,
  ),
  pins(
    shortLabel: 'Épingles',
    title: 'Multi-épingles',
    subtitle: 'Pose 2 ou 3 points (départ, refuge, sommet) pour englober le raid.',
    icon: Icons.push_pin_rounded,
  ),
  smartPacks(
    shortLabel: 'Packs',
    title: 'Packs déjà prêts',
    subtitle: 'Suggestions calculées depuis ta position et ton Carnet.',
    icon: Icons.inventory_2_rounded,
  );

  const OfflineSelectionMode({
    required this.shortLabel,
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  final String shortLabel;
  final String title;
  final String subtitle;
  final IconData icon;
}
