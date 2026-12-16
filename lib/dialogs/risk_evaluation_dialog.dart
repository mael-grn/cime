import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_typography.dart';
import 'package:cime/dialogs/cime_bottom_sheet.dart';
import 'package:cime/models/snow_profile.dart';
import 'package:cime/utils/avalanche_risk_utils.dart';
import 'package:cime/widgets/cime_close_button.dart';
import 'package:cime/widgets/cime_info_panel.dart';

/// Popup de détail de l'évaluation du risque : données BERA en haut,
/// puis données calculées du point sélectionné en dessous.
final class RiskEvaluationDialog extends StatelessWidget {
  const RiskEvaluationDialog({
    super.key,
    required this.estimate,
  });

  final SnowPointEstimate estimate;

  static Future<void> show(
    BuildContext context, {
    required SnowPointEstimate estimate,
  }) {
    return CimeBottomSheet.show<void>(
      context,
      builder: (_) => RiskEvaluationDialog(estimate: estimate),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = isDark ? AppColors.snowWhite : AppColors.inkBlack;
    final secondaryText = AppColors.secondaryText(isDark);
    final bera = estimate.bera;
    final hasBera = bera != null && bera.riskMax > 0;

    final beraRisk = hasBera ? bera.riskForElevation(estimate.elevationM) : 0;
    final mask = hasBera
        ? AvalancheRiskUtils.dangerousAspectMask(bera.dangerousAspects)
        : 0;
    final level = hasBera
        ? AvalancheRiskUtils.riskLevel(
            beraRisk: beraRisk,
            slopeDeg: estimate.slopeDeg,
            aspectDeg: estimate.aspectDeg,
            dangerousMask: mask,
          )
        : -1;

    final isAspectDangerous =
        hasBera && bera.dangerousAspects.contains(estimate.aspectCardinal);
    final beraHighRisk = hasBera
        ? (bera.altitudeLimitM != null && bera.riskHigh > 0
            ? bera.riskHigh
            : bera.riskMax)
        : 0;
    final beraNoteText = hasBera ? '$beraHighRisk/5' : 'Indisponible';
    final beraNoteSub = hasBera
        ? (bera.altitudeLimitM != null
            ? 'À partir de ${bera.altitudeLimitM} m'
            : bera.riskLabel)
        : null;

    return Stack(
      children: <Widget>[
        SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(right: 46),
                child: Text(
                  'Évaluation du risque',
                  style: AppTypography.sectionTitle.copyWith(
                    color: primaryText,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              CimeInfoPanel(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    _SectionLabel(
                      title: hasBera ? 'BERA · ${bera.massifName}' : 'BERA',
                      color: secondaryText,
                    ),
                    const SizedBox(height: 12),
                    _DetailRow(
                      label: 'Indice BERA',
                      value: beraNoteText,
                      sublabel: beraNoteSub,
                      dotColor: hasBera ? _colorForBera(beraHighRisk) : null,
                      primaryText: primaryText,
                      secondaryText: secondaryText,
                    ),
                    if (hasBera && bera.dangerousAspects.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 12),
                      _DetailRow(
                        label: 'Pentes concernées',
                        value: bera.dangerousAspects.join(', '),
                        primaryText: primaryText,
                        secondaryText: secondaryText,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 20),
              _SectionLabel(
                title: 'Point sélectionné',
                color: secondaryText,
              ),
              const SizedBox(height: 10),
              _DetailRow(
                label: 'Risque estimé',
                value: _labelForLevel(level),
                dotColor: _colorForLevel(level),
                primaryText: primaryText,
                secondaryText: secondaryText,
              ),
              const SizedBox(height: 12),
              _DetailRow(
                label: 'Altitude',
                value: '${estimate.elevationM.round()} m',
                primaryText: primaryText,
                secondaryText: secondaryText,
              ),
              const SizedBox(height: 12),
              _DetailRow(
                label: 'Degré de pente',
                value: '${estimate.slopeDeg.round()}°',
                sublabel: _slopeHint(estimate.slopeDeg),
                primaryText: primaryText,
                secondaryText: secondaryText,
              ),
              const SizedBox(height: 12),
              _DetailRow(
                label: 'Exposition',
                value: estimate.aspectCardinal,
                sublabel: hasBera && bera.dangerousAspects.isNotEmpty
                    ? (isAspectDangerous
                        ? 'Versant défavorable'
                        : 'Hors secteurs critiques')
                    : null,
                primaryText: primaryText,
                secondaryText: secondaryText,
              ),
              const SizedBox(height: 18),
              Text(
                'Aide à la décision uniquement. Consultez le BERA complet, évaluez le terrain et emportez DVA, pelle et sonde.',
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.35,
                  color: secondaryText,
                ),
              ),
            ],
          ),
        ),
        Positioned(
          top: CimeCloseButton.cornerInset,
          right: CimeCloseButton.cornerInset,
          child: CimeCloseButton(
            onTap: () => Navigator.of(context).maybePop(),
          ),
        ),
      ],
    );
  }

  static Color _colorForBera(int risk) => switch (risk) {
        1 => AppColors.positiveGreen,
        2 => AppColors.slope30,
        3 => AppColors.slope35,
        4 => AppColors.slope40,
        5 => AppColors.slope45,
        _ => AppColors.neutralGray,
      };

  static Color _colorForLevel(int level) => switch (level) {
        0 => AppColors.positiveGreen,
        1 => AppColors.slope30,
        2 => AppColors.slope35,
        3 => AppColors.slope40,
        4 => AppColors.slope45,
        _ => AppColors.neutralGray,
      };

  static String _labelForLevel(int level) => switch (level) {
        0 => 'Faible',
        1 => 'Modéré',
        2 => 'Marqué',
        3 => 'Fort',
        4 => 'Extrême',
        _ => 'Indisponible',
      };

  static String _slopeHint(double slopeDeg) {
    if (slopeDeg < 28.0) return 'Pente faible (< 28°)';
    if (slopeDeg < 30.0) return 'Seuil de départ (28–30°)';
    if (slopeDeg < 35.0) return 'Pente soutenue (30–35°)';
    if (slopeDeg < 40.0) return 'Pente raide (35–40°)';
    if (slopeDeg <= 50.0) return 'Très raide (40–50°)';
    return 'Extrême (> 50°)';
  }
}

final class _SectionLabel extends StatelessWidget {
  const _SectionLabel({
    required this.title,
    required this.color,
  });

  final String title;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text(
      title.toUpperCase(),
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.6,
        color: color,
      ),
    );
  }
}

final class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    required this.primaryText,
    required this.secondaryText,
    this.sublabel,
    this.dotColor,
  });

  final String label;
  final String value;
  final String? sublabel;
  final Color? dotColor;
  final Color primaryText;
  final Color secondaryText;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                label,
                style: AppTypography.listTitle.copyWith(color: primaryText),
              ),
              if (sublabel != null) ...<Widget>[
                const SizedBox(height: 2),
                Text(
                  sublabel ?? '',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: secondaryText,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 12),
        if (dotColor != null) ...<Widget>[
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 7),
        ],
        Text(
          value,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: primaryText,
          ),
        ),
      ],
    );
  }
}
