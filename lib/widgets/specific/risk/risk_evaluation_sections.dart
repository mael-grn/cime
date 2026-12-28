// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_typography.dart';
import 'package:cime/models/bera_bulletin.dart';
import 'package:cime/widgets/generic/cime_grouped_column.dart';

/// Utilitaires d'affichage partagés entre l'évaluation de risque sur point
/// et l'évaluation de risque d'une piste freeride.
abstract final class RiskEvaluationUi {
  static Color colorForBera(int risk) => switch (risk) {
        1 => AppColors.positiveGreen,
        2 => AppColors.slope30,
        3 => AppColors.slope35,
        4 => AppColors.slope40,
        5 => AppColors.slope45,
        _ => AppColors.neutralGray,
      };

  static Color colorForLevel(int level) => switch (level) {
        0 => AppColors.positiveGreen,
        1 => AppColors.slope30,
        2 => AppColors.slope35,
        3 => AppColors.slope40,
        4 => AppColors.slope45,
        _ => AppColors.neutralGray,
      };

  static String labelForLevel(int level) => switch (level) {
        0 => 'Faible',
        1 => 'Modéré',
        2 => 'Marqué',
        3 => 'Fort',
        4 => 'Extrême',
        _ => 'Indisponible',
      };
}

final class RiskSectionLabel extends StatelessWidget {
  const RiskSectionLabel({
    super.key,
    required this.title,
    required this.color,
  });

  final String title;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.6,
          color: color,
        ),
      ),
    );
  }
}

final class RiskDetailRow extends StatelessWidget {
  const RiskDetailRow({
    super.key,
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
                  style: TextStyle(fontSize: 12.5, color: secondaryText),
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
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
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

/// Section complète affichant l'ensemble des informations du bulletin BERA.
final class RiskBeraSection extends StatelessWidget {
  const RiskBeraSection({
    super.key,
    required this.bera,
    required this.primaryText,
    required this.secondaryText,
    this.isRateLimited = false,
  });

  final BeraBulletin? bera;
  final Color primaryText;
  final Color secondaryText;
  final bool isRateLimited;

  static const String rateLimitMessage =
      'Serveur temporairement saturé — réessayez dans une minute';

  @override
  Widget build(BuildContext context) {
    final bulletin = bera;
    final hasBera = bulletin != null && bulletin.riskMax > 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        RiskSectionLabel(
          title: hasBera ? 'BERA · ${bulletin.massifName}' : 'BERA',
          color: secondaryText,
        ),
        const SizedBox(height: 10),
        CimeGroupedColumn(
          itemPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          children: _buildRows(bulletin, hasBera),
        ),
      ],
    );
  }

  List<Widget> _buildRows(BeraBulletin? bulletin, bool hasBera) {
    if (!hasBera || bulletin == null) {
      return <Widget>[
        RiskDetailRow(
          label: 'Indice BERA',
          value: 'Indisponible',
          sublabel: isRateLimited
              ? rateLimitMessage
              : 'Hors massif couvert ou sans cache hors-ligne',
          dotColor: AppColors.neutralGray,
          primaryText: primaryText,
          secondaryText: secondaryText,
        ),
      ];
    }

    final limit = bulletin.altitudeLimitM;
    final beraMainRisk = limit != null && bulletin.riskHigh > 0
        ? bulletin.riskHigh
        : bulletin.riskMax;
    final beraSublabel =
        limit != null && bulletin.riskLow > 0 && bulletin.riskHigh > 0
            ? '< $limit m : ${bulletin.riskLow}/5 · ≥ $limit m : ${bulletin.riskHigh}/5'
            : bulletin.riskLabel;

    return <Widget>[
      RiskDetailRow(
        label: 'Indice BERA',
        value: '$beraMainRisk/5',
        sublabel: beraSublabel,
        dotColor: RiskEvaluationUi.colorForBera(beraMainRisk),
        primaryText: primaryText,
        secondaryText: secondaryText,
      ),
      if (bulletin.dangerousAspects.isNotEmpty)
        RiskDetailRow(
          label: 'Pentes concernées',
          value: bulletin.dangerousAspects.join(', '),
          primaryText: primaryText,
          secondaryText: secondaryText,
        ),
      if (bulletin.riskComment.isNotEmpty)
        _BeraTextBlock(
          title: 'Commentaire du bulletin',
          body: bulletin.riskComment,
          primaryText: primaryText,
          secondaryText: secondaryText,
        ),
      if (bulletin.stabilitySummary.isNotEmpty)
        _BeraTextBlock(
          title: 'Stabilité du manteau',
          body: bulletin.stabilitySummary,
          primaryText: primaryText,
          secondaryText: secondaryText,
        ),
      if (bulletin.snowpackSummary.isNotEmpty)
        _BeraTextBlock(
          title: 'Qualité de la neige',
          body: bulletin.snowpackSummary,
          primaryText: primaryText,
          secondaryText: secondaryText,
        ),
    ];
  }
}

final class _BeraTextBlock extends StatelessWidget {
  const _BeraTextBlock({
    required this.title,
    required this.body,
    required this.primaryText,
    required this.secondaryText,
  });

  final String title;
  final String body;
  final Color primaryText;
  final Color secondaryText;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          title,
          style: AppTypography.listTitle.copyWith(color: primaryText),
        ),
        const SizedBox(height: 6),
        Text(
          body,
          style: TextStyle(
            fontSize: 13,
            height: 1.45,
            color: secondaryText,
          ),
        ),
      ],
    );
  }
}

final class RiskSafetyDisclaimer extends StatelessWidget {
  const RiskSafetyDisclaimer({
    super.key,
    required this.message,
    required this.secondaryText,
  });

  final String message;
  final Color secondaryText;

  @override
  Widget build(BuildContext context) {
    return CimeGroupedColumn(
      itemPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      children: <Widget>[
        Text(
          message,
          style: TextStyle(
            fontSize: 12.5,
            height: 1.45,
            color: secondaryText,
          ),
        ),
      ],
    );
  }
}
