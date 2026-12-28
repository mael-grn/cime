// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_typography.dart';
import 'package:cime/models/snow_profile.dart';
import 'package:cime/utils/avalanche_risk_utils.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/views/map/risk_evaluation_page.dart';
import 'package:cime/views/map/snow_analysis_page.dart';
import 'package:cime/widgets/generic/cime_grouped_column.dart';
import 'package:cime/widgets/generic/cime_loader.dart';
import 'package:cime/widgets/specific/risk/risk_evaluation_sections.dart';

/// Section affichant la qualité de neige et le risque d'avalanche sur la fiche
/// d'un point, tracé ou activité dans le Carnet : les 2 lignes sont visibles dès
/// l'ouverture (non cliquables avec `CimeLoader`), puis deviennent cliquables
/// dès que les valeurs sont chargées.
final class CarnetPointConditionsSection extends StatelessWidget {
  const CarnetPointConditionsSection({
    super.key,
    required this.estimate,
    required this.isLoading,
    this.onOpenSnowAnalysis,
  });

  final SnowPointEstimate? estimate;
  final bool isLoading;
  final VoidCallback? onOpenSnowAnalysis;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);
    final secondaryText = AppColors.secondaryText(isDark);
    final data = estimate;

    final String? snowValue;
    final String? riskValue;
    if (data != null) {
      snowValue = data.profile.quality.label;
      final bera = data.bera;
      final hasBera = bera != null && bera.riskMax > 0;
      final beraRisk = hasBera ? bera.riskForElevation(data.elevationM) : 0;
      final mask = hasBera
          ? AvalancheRiskUtils.dangerousAspectMask(bera.dangerousAspects)
          : 0;
      final riskLevel = hasBera
          ? AvalancheRiskUtils.riskLevel(
              beraRisk: beraRisk,
              slopeDeg: data.slopeDeg,
              aspectDeg: data.aspectDeg,
              dangerousMask: mask,
            )
          : -1;
      riskValue = RiskEvaluationUi.labelForLevel(riskLevel);
    } else {
      snowValue = null;
      riskValue = null;
    }

    return CimeGroupedColumn(
      itemPadding: EdgeInsets.zero,
      children: <Widget>[
        _buildRow(
          label: 'Qualité de la neige',
          value: snowValue,
          loading: isLoading && data == null,
          primaryText: primaryText,
          secondaryText: secondaryText,
          onTap: data == null
              ? null
              : () {
                  CimeHaptics.selection();
                  final custom = onOpenSnowAnalysis;
                  if (custom != null) {
                    custom();
                  } else {
                    SnowAnalysisPage.push(context, estimate: data);
                  }
                },
        ),
        _buildRow(
          label: 'Risque avalanche',
          value: riskValue,
          loading: isLoading && data == null,
          primaryText: primaryText,
          secondaryText: secondaryText,
          onTap: data == null
              ? null
              : () {
                  CimeHaptics.selection();
                  RiskEvaluationPage.push(context, estimate: data);
                },
        ),
      ],
    );
  }

  Widget _buildRow({
    required String label,
    required String? value,
    required bool loading,
    required Color primaryText,
    required Color secondaryText,
    required VoidCallback? onTap,
  }) {
    final content = Row(
      children: <Widget>[
        Expanded(
          child: Text(
            label,
            style: AppTypography.listTitle.copyWith(color: primaryText),
          ),
        ),
        const SizedBox(width: 10),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 280),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          layoutBuilder: (currentChild, previousChildren) {
            return Stack(
              alignment: Alignment.centerRight,
              children: <Widget>[
                ...previousChildren,
                ?currentChild,
              ],
            );
          },
          transitionBuilder: (child, animation) {
            return FadeTransition(
              opacity: animation,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.88, end: 1.0).animate(animation),
                alignment: Alignment.centerRight,
                child: child,
              ),
            );
          },
          child: loading
              ? SizedBox(
                  key: const ValueKey<String>('loading'),
                  height: 20,
                  child: Center(
                    child: CimeLoader(size: 16, color: primaryText),
                  ),
                )
              : Row(
                  key: ValueKey<String>(value ?? 'empty'),
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      value ?? '—',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: value != null ? primaryText : secondaryText,
                      ),
                    ),
                    if (onTap != null) ...<Widget>[
                      const SizedBox(width: 6),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: secondaryText,
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );

    return IgnorePointer(
      ignoring: loading || onTap == null,
      child: CimeGroupedTapTile(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
        onTap: (loading || onTap == null) ? () {} : onTap,
        child: content,
      ),
    );
  }
}
