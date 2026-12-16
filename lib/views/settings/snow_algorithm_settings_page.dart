import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/widgets/cime_grouped_column.dart';
import 'package:cime/widgets/cime_sub_page.dart';
import 'package:cime/widgets/snow_algo_guide_graphics.dart';
import 'package:cime/widgets/snow_param_tile.dart';

/// Page explicative (lecture seule) détaillant le fonctionnement de l'algorithme
/// neige : sources de données, chaîne de calcul et liste des paramètres qui
/// influencent le résultat.
final class SnowAlgorithmSettingsPage extends StatelessWidget {
  const SnowAlgorithmSettingsPage({super.key});

  static Future<void> push(BuildContext context) {
    return CimeSubPage.push<void>(
      context,
      builder: (_) => const SnowAlgorithmSettingsPage(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);
    final secondaryText = AppColors.secondaryText(isDark);

    return CimeSubPage(
      title: 'Algorithme neige',
      children: <Widget>[
        // Bannière illustrée d'introduction
        ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: SizedBox(
            height: 144,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                Image.asset(
                  'assets/images/snow/snow_current.jpg',
                  fit: BoxFit.cover,
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[
                        Colors.black.withValues(alpha: 0.10),
                        Colors.black.withValues(alpha: 0.68),
                      ],
                    ),
                  ),
                ),
                const Positioned(
                  left: 16,
                  right: 16,
                  bottom: 14,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Comment l\'algorithme calcule la neige',
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'Croise météo horaire, relief 3D et mesures terrain pour estimer la hauteur et la qualité de neige.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 22),

        // 1. Sources de données
        const SnowParamSectionHeader(title: 'Données d\'entrée'),
        CimeGroupedColumn(
          itemPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          children: <Widget>[
            _ParamRow(
              icon: Icons.cloud_outlined,
              title: 'Météo horaire (Open-Meteo / AROME)',
              impact:
                  'Température, humidité, précipitations, vent, rayonnement solaire, nébulosité et isotherme 0 °C heure par heure.',
              primaryText: primaryText,
              secondaryText: secondaryText,
            ),
            _ParamRow(
              icon: Icons.terrain_outlined,
              title: 'Modèle de terrain 3D (MNT Terrarium)',
              impact:
                  'Altitude exacte, pente, orientation et masque d\'horizon 360° sur 5 km autour du point inspecté.',
              primaryText: primaryText,
              secondaryText: secondaryText,
            ),
            _ParamRow(
              icon: Icons.sensors_outlined,
              title: 'Balises Nivôse (Météo-France DPObs)',
              impact:
                  'Hauteurs de neige réelles mesurées en altitude pour recaler la simulation par régression monotone (PAVA).',
              primaryText: primaryText,
              secondaryText: secondaryText,
            ),
            _ParamRow(
              icon: Icons.warning_amber_rounded,
              title: 'BERA officiel (Météo-France DPBRA)',
              impact:
                  'Risque avalanche du massif, seuil d\'altitude et orientations critiques croisés avec le point inspecté.',
              primaryText: primaryText,
              secondaryText: secondaryText,
            ),
          ],
        ),
        const SizedBox(height: 22),

        // 2. Chaîne de calcul
        const SnowParamSectionHeader(title: 'Étapes du calcul'),
        const CimeGroupedColumn(
          itemPadding: EdgeInsets.all(16),
          children: <Widget>[SnowPipelineDiagram()],
        ),
        const SizedBox(height: 22),

        // 3. Paramètres qui influencent la qualité et la hauteur
        const SnowParamSectionHeader(title: 'Paramètres pris en compte'),
        CimeGroupedColumn(
          itemPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          children: <Widget>[
            _ParamRow(
              icon: Icons.thermostat_outlined,
              title: 'Altitude, gradient thermique & inversions',
              impact:
                  'Ajuste la température au point exact (via l\'iso-0 °C, en préservant les inversions de vallée) et renforce les précipitations avec l\'altitude jusqu\'à 2 900 m.',
              primaryText: primaryText,
              secondaryText: secondaryText,
            ),
            _ParamRow(
              icon: Icons.water_drop_outlined,
              title: 'Humidité & bulbe humide (pluie / neige)',
              impact:
                  'Détermine la fraction neige vs pluie à chaque heure : un air sec abaisse la limite pluie-neige, tandis que la pluie sur neige crée humidification ou croûte.',
              primaryText: primaryText,
              secondaryText: secondaryText,
            ),
            _ParamRow(
              icon: Icons.wb_sunny_outlined,
              title: 'Exposition, pente & ombres portées 360°',
              impact:
                  'Projette le soleil direct et diffus sur la pente réelle et coupe le rayonnement dès qu\'une crête environnante masque le soleil (faces Nord / combes préservées).',
              primaryText: primaryText,
              secondaryText: secondaryText,
            ),
            _ParamRow(
              icon: Icons.nights_stay_outlined,
              title: 'Ciel clair & refroidissement nocturne (IR)',
              impact:
                  'Par nuit dégagée et calme, abaisse la température de surface pour calculer le regel nocturne, l\'épaisseur de croûte et le nombre de cycles gel/dégel.',
              primaryText: primaryText,
              secondaryText: secondaryText,
            ),
            _ParamRow(
              icon: Icons.air_rounded,
              title: 'Vitesse et direction du vent',
              impact:
                  'Au-delà du seuil d\'envol, durcit la surface (neige ventée), détruit la poudre récente, érode les versants au vent et charge les pentes sous le vent.',
              primaryText: primaryText,
              secondaryText: secondaryText,
            ),
            _ParamRow(
              icon: Icons.compress_rounded,
              title: 'Ancienneté, tassement & eau liquide',
              impact:
                  'Fait vieillir la fraîche, tasse la densité de surface, draine l\'eau liquide et arbitre entre poudre fraîche, froide tassée, moquette, croûte ou neige humide.',
              primaryText: primaryText,
              secondaryText: secondaryText,
            ),
            _ParamRow(
              icon: Icons.landscape_outlined,
              title: 'Raideur de pente (rétention)',
              impact:
                  'Au-delà de 35°, réduit progressivement la neige retenue jusqu\'à 0 cm sur les parois très raides (>= 65°).',
              primaryText: primaryText,
              secondaryText: secondaryText,
            ),
          ],
        ),
        const SizedBox(height: 22),

        // 4. Limites & sécurité
        const SnowParamSectionHeader(title: 'Limites & sécurité'),
        CimeGroupedColumn(
          itemPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          children: <Widget>[
            Text(
              'Cet algorithme est une aide à la décision uniquement. '
              'Il ne prend pas en compte le couvert forestier ni les micro-reliefs locaux : '
              'consultez toujours le BERA officiel, emportez DVA, pelle et sonde, '
              'et évaluez les conditions sur le terrain.',
              style: TextStyle(
                fontSize: 13,
                height: 1.45,
                color: secondaryText,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

final class _ParamRow extends StatelessWidget {
  const _ParamRow({
    required this.icon,
    required this.title,
    required this.impact,
    required this.primaryText,
    required this.secondaryText,
  });

  final IconData icon;
  final String title;
  final String impact;
  final Color primaryText;
  final Color secondaryText;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 19, color: primaryText),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: primaryText,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                impact,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.4,
                  color: secondaryText,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
