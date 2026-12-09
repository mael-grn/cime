import 'dart:ui';

/// Qualité estimée de la neige en surface.
enum SnowQuality {
  bare(
    label: 'Sol nu',
    shortLabel: 'Nu',
    color: Color(0x00000000),
    r: 0,
    g: 0,
    b: 0,
    a: 0,
  ),
  powder(
    label: 'Poudre froide',
    shortLabel: 'Poudre',
    color: Color(0xFF38BDF8),
    r: 56,
    g: 189,
    b: 248,
    a: 185,
  ),
  windPacked(
    label: 'Neige ventée',
    shortLabel: 'Ventée',
    color: Color(0xFF6366F1),
    r: 99,
    g: 102,
    b: 241,
    a: 185,
  ),
  crust(
    label: 'Croûte regel',
    shortLabel: 'Croûte',
    color: Color(0xFFA855F7),
    r: 168,
    g: 85,
    b: 247,
    a: 185,
  ),
  springCorn(
    label: 'Moquette',
    shortLabel: 'Moquette',
    color: Color(0xFF10B981),
    r: 16,
    g: 185,
    b: 129,
    a: 185,
  ),
  wet(
    label: 'Neige humide',
    shortLabel: 'Humide',
    color: Color(0xFFF59E0B),
    r: 245,
    g: 158,
    b: 11,
    a: 185,
  );

  const SnowQuality({
    required this.label,
    required this.shortLabel,
    required this.color,
    required this.r,
    required this.g,
    required this.b,
    required this.a,
  });

  final String label;
  final String shortLabel;
  final Color color;
  final int r;
  final int g;
  final int b;
  final int a;
}
