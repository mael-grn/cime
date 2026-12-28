// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/models/snow_profile.dart';
import 'package:cime/utils/avalanche_risk_utils.dart';
import 'package:cime/utils/geo_utils.dart';
import 'package:cime/widgets/generic/cime_grouped_column.dart';
import 'package:cime/widgets/generic/cime_sub_page.dart';
import 'package:cime/widgets/specific/risk/risk_evaluation_sections.dart';

/// Sous-page dédiée à l'évaluation du risque avalanche d'un point inspecté :
/// synthèse du point (risque, pente, exposition, altitude), puis bulletin BERA complet.
final class RiskEvaluationPage extends StatelessWidget {
  const RiskEvaluationPage({
    super.key,
    required this.estimate,
  });

  final SnowPointEstimate estimate;

  static Future<void> push(
    BuildContext context, {
    required SnowPointEstimate estimate,
  }) {
    return CimeSubPage.push<void>(
      context,
      builder: (_) => RiskEvaluationPage(estimate: estimate),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);
    final secondaryText = AppColors.secondaryText(isDark);
    final bera = estimate.bera;
    final hasBera = bera != null && bera.riskMax > 0;
    final isRateLimited = AppScope.of(context).snowController.isBeraRateLimited;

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

    return CimeSubPage(
      title: 'Évaluation du risque',
      children: <Widget>[
        RiskSectionLabel(title: 'Synthèse', color: secondaryText),
        const SizedBox(height: 10),
        CimeGroupedColumn(
          itemPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          children: <Widget>[
            RiskDetailRow(
              label: 'Risque estimé',
              value: RiskEvaluationUi.labelForLevel(level),
              sublabel: hasBera
                  ? null
                  : (isRateLimited
                      ? RiskBeraSection.rateLimitMessage
                      : 'BERA indisponible pour ce secteur'),
              dotColor: RiskEvaluationUi.colorForLevel(level),
              primaryText: primaryText,
              secondaryText: secondaryText,
            ),
            RiskDetailRow(
              label: 'Degré de pente',
              value: '${estimate.slopeDeg.round()}°',
              primaryText: primaryText,
              secondaryText: secondaryText,
            ),
            RiskDetailRow(
              label: 'Exposition',
              value: estimate.aspectCardinal,
              primaryText: primaryText,
              secondaryText: secondaryText,
            ),
            RiskDetailRow(
              label: 'Altitude',
              value: GeoUtils.formatElevation(estimate.elevationM),
              primaryText: primaryText,
              secondaryText: secondaryText,
            ),
          ],
        ),
        const SizedBox(height: 22),
        RiskBeraSection(
          bera: bera,
          primaryText: primaryText,
          secondaryText: secondaryText,
          isRateLimited: isRateLimited,
        ),
        const SizedBox(height: 20),
        RiskSafetyDisclaimer(
          message:
              'Aide à la décision uniquement. Consultez le BERA complet, évaluez le terrain et emportez DVA, pelle et sonde.',
          secondaryText: secondaryText,
        ),
      ],
    );
  }
}
