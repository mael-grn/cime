// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/models/freeride_avalanche_assessment.dart';
import 'package:cime/utils/geo_utils.dart';
import 'package:cime/widgets/generic/cime_grouped_column.dart';
import 'package:cime/widgets/generic/cime_sub_page.dart';
import 'package:cime/widgets/specific/risk/risk_evaluation_sections.dart';

/// Sous-page détaillée d'évaluation du risque d'avalanche d'une piste freeride,
/// croisant son profil topographique (pente, exposition, altitude) et le BERA complet.
final class FreerideRiskPage extends StatelessWidget {
  const FreerideRiskPage({
    super.key,
    required this.pisteTitle,
    required this.assessment,
  });

  final String pisteTitle;
  final FreerideAvalancheAssessment assessment;

  static Future<void> push(
    BuildContext context, {
    required String pisteTitle,
    required FreerideAvalancheAssessment assessment,
  }) {
    return CimeSubPage.push<void>(
      context,
      builder: (_) => FreerideRiskPage(
        pisteTitle: pisteTitle,
        assessment: assessment,
      ),
    );
  }

  static Color colorForLevel(int level) => RiskEvaluationUi.colorForLevel(level);
  static String labelForLevel(int level) => RiskEvaluationUi.labelForLevel(level);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);
    final secondaryText = AppColors.secondaryText(isDark);
    final hasBera = assessment.hasBera;
    final isRateLimited = AppScope.of(context).snowController.isBeraRateLimited;

    return CimeSubPage(
      title: pisteTitle,
      children: <Widget>[
        RiskSectionLabel(title: 'Synthèse', color: secondaryText),
        const SizedBox(height: 10),
        CimeGroupedColumn(
          itemPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          children: <Widget>[
            RiskDetailRow(
              label: 'Risque estimé',
              value: RiskEvaluationUi.labelForLevel(assessment.maxRiskLevel),
              sublabel: _exposedSublabel(hasBera, isRateLimited),
              dotColor: RiskEvaluationUi.colorForLevel(assessment.maxRiskLevel),
              primaryText: primaryText,
              secondaryText: secondaryText,
            ),
            RiskDetailRow(
              label: 'Degré de pente',
              value: 'Max ${assessment.maxSlopeDeg.round()}°',
              primaryText: primaryText,
              secondaryText: secondaryText,
            ),
            RiskDetailRow(
              label: 'Exposition',
              value: assessment.aspects.take(3).join(', '),
              primaryText: primaryText,
              secondaryText: secondaryText,
            ),
            RiskDetailRow(
              label: 'Altitude',
              value:
                  '${GeoUtils.formatElevation(assessment.maxElevationM)} → ${GeoUtils.formatElevation(assessment.minElevationM)}',
              primaryText: primaryText,
              secondaryText: secondaryText,
            ),
          ],
        ),
        const SizedBox(height: 22),
        RiskBeraSection(
          bera: assessment.bera,
          primaryText: primaryText,
          secondaryText: secondaryText,
          isRateLimited: isRateLimited,
        ),
        const SizedBox(height: 20),
        RiskSafetyDisclaimer(
          message:
              'Aide à la décision uniquement. Une piste freeride n’est pas sécurisée contre les avalanches. Consultez le BERA complet, évaluez le terrain et emportez DVA, pelle et sonde.',
          secondaryText: secondaryText,
        ),
      ],
    );
  }

  String? _exposedSublabel(bool hasBera, bool isRateLimited) {
    if (!hasBera) {
      return isRateLimited
          ? RiskBeraSection.rateLimitMessage
          : 'BERA indisponible pour ce secteur';
    }
    final pct = (assessment.exposedRatio * 100.0).round();
    if (pct <= 0) return 'Aucune pente critique détectée sur le tracé';
    return '$pct % du tracé en zone exposée';
  }
}
