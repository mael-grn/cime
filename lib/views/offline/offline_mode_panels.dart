import 'package:material_ui/material_ui.dart';
import 'package:cime/core/config/french_ski_resorts.dart';
import 'package:cime/core/config/meteo_france_config.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/widgets/cime_press_darken.dart';

/// Liste horizontale des massifs alpins alignés sur le BERA.
final class MassifSelectorStrip extends StatelessWidget {
  const MassifSelectorStrip({
    super.key,
    required this.selectedId,
    required this.onSelect,
  });

  final int selectedId;
  final ValueChanged<BeraMassif> onSelect;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: MeteoFranceConfig.massifs.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final m = MeteoFranceConfig.massifs[index];
          final active = m.id == selectedId;
          return _ChoiceChipPill(
            label: m.name,
            active: active,
            isDark: isDark,
            onTap: () {
              CimeHaptics.selection();
              onSelect(m);
            },
          );
        },
      ),
    );
  }
}

/// Liste horizontale des principales stations de ski françaises.
final class ResortSelectorStrip extends StatelessWidget {
  const ResortSelectorStrip({
    super.key,
    required this.selectedName,
    required this.onSelect,
  });

  final String selectedName;
  final ValueChanged<SkiResortPoint> onSelect;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final resorts = FrenchSkiResorts.all.take(20).toList(growable: false);
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: resorts.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final r = resorts[index];
          return _ChoiceChipPill(
            label: r.name,
            active: r.name == selectedName,
            isDark: isDark,
            onTap: () {
              CimeHaptics.selection();
              onSelect(r);
            },
          );
        },
      ),
    );
  }
}

/// Sélecteur de profil de qualité pour l'assistant 2 étapes.
final class AssistantTierStrip extends StatelessWidget {
  const AssistantTierStrip({
    super.key,
    required this.selectedIndex,
    required this.onSelect,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;

  static const List<(String label, String detail)> _tiers =
      <(String, String)>[
    ('Léger', 'IGN + piste · ~8 Mo'),
    ('Standard', '+ Satellite & pentes · ~24 Mo'),
    ('Complet', '+ Table 4D & BERA · ~28 Mo'),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = AppColors.primaryText(isDark);
    final muted = AppColors.secondaryText(isDark);

    return Row(
      children: <Widget>[
        for (var i = 0; i < _tiers.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: CimePressable(
              onTap: () {
                CimeHaptics.selection();
                onSelect(i);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: i == selectedIndex
                      ? (isDark
                          ? AppColors.pureWhite.withAlpha(0x28)
                          : AppColors.inkBlack.withAlpha(0x14))
                      : (isDark
                          ? AppColors.pureWhite.withAlpha(0x0D)
                          : AppColors.inkBlack.withAlpha(0x06)),
                  border: Border.all(
                    color: i == selectedIndex ? primary : Colors.transparent,
                    width: 1.4,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      _tiers[i].$1,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: primary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _tiers[i].$2,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 10, color: muted),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Cartes « Packs déjà prêts » basées sur la position et le Carnet.
final class SmartPacksStrip extends StatelessWidget {
  const SmartPacksStrip({
    super.key,
    required this.selectedIndex,
    required this.onSelect,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;

  static const List<(String name, String info)> packs = <(String, String)>[
    ('Autour de Chamonix', '12 km² · ~18 Mo'),
    ('Mont-Blanc Express', '28 km² · ~34 Mo'),
    ('Dernière trace Carnet', 'Corridor 2 km · ~9 Mo'),
    ('Refuge & Sommet', '2 zones · ~14 Mo'),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      height: 54,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: packs.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final p = packs[index];
          final active = index == selectedIndex;
          return _ChoiceChipPill(
            label: '${p.$1} · ${p.$2}',
            active: active,
            isDark: isDark,
            onTap: () {
              CimeHaptics.selection();
              onSelect(index);
            },
          );
        },
      ),
    );
  }
}

final class _ChoiceChipPill extends StatelessWidget {
  const _ChoiceChipPill({
    required this.label,
    required this.active,
    required this.isDark,
    required this.onTap,
  });

  final String label;
  final bool active;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final primary = AppColors.primaryText(isDark);
    return CimePressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          color: active
              ? (isDark
                  ? AppColors.pureWhite.withAlpha(0x2B)
                  : AppColors.inkBlack.withAlpha(0x16))
              : (isDark
                  ? AppColors.pureWhite.withAlpha(0x10)
                  : AppColors.inkBlack.withAlpha(0x08)),
          border: Border.all(
            color: active ? primary : Colors.transparent,
            width: 1.2,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
            color: primary,
          ),
        ),
      ),
    );
  }
}
