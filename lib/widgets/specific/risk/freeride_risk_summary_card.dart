// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/models/freeride_avalanche_assessment.dart';
import 'package:cime/views/map/freeride_risk_page.dart';
import 'package:cime/widgets/generic/cime_grouped_column.dart';
import 'package:cime/widgets/generic/cime_loader.dart';

/// Carte synthétique cliquable du risque d'avalanche dans la popup d'une piste freeride.
final class FreerideRiskSummaryCard extends StatelessWidget {
  const FreerideRiskSummaryCard({
    super.key,
    required this.assessment,
    required this.isLoading,
    required this.tileColor,
    required this.onTap,
    this.isRateLimited = false,
  });

  final FreerideAvalancheAssessment? assessment;
  final bool isLoading;
  final Color tileColor;
  final VoidCallback? onTap;
  final bool isRateLimited;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);
    final secondaryText = AppColors.secondaryText(isDark);
    final data = assessment;
    final subtitle = _buildSubtitle(data);

    final content = Row(
      children: <Widget>[
        Icon(Icons.warning_amber_rounded, size: 19, color: secondaryText),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                'Risque avalanche',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: primaryText,
                ),
              ),
              if (subtitle != null) ...<Widget>[
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: secondaryText),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 10),
        _buildTrailing(data, primaryText, secondaryText),
      ],
    );

    final tapCallback = onTap;
    return CimeGroupedColumn(
      tileColor: tileColor,
      outerRadius: 22,
      innerRadius: 6,
      itemPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      children: <Widget>[
        if (tapCallback != null)
          CimeGroupedTapTile(
            onTap: tapCallback,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: content,
          )
        else
          content,
      ],
    );
  }

  Widget _buildTrailing(
    FreerideAvalancheAssessment? data,
    Color primaryText,
    Color secondaryText,
  ) {
    if (isLoading) {
      return CimeLoader(size: 16, color: secondaryText);
    }

    final level = data?.maxRiskLevel ?? -1;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: FreerideRiskPage.colorForLevel(level),
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 7),
        Text(
          FreerideRiskPage.labelForLevel(level),
          style: TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
            color: primaryText,
          ),
        ),
        if (onTap != null) ...<Widget>[
          const SizedBox(width: 4),
          Icon(
            Icons.chevron_right_rounded,
            size: 19,
            color: secondaryText,
          ),
        ],
      ],
    );
  }

  String? _buildSubtitle(FreerideAvalancheAssessment? data) {
    if (isLoading) return 'Analyse pente, expo et BERA…';
    if (data == null) return 'Données terrain indisponibles';

    final parts = <String>[
      'Max ${data.maxSlopeDeg.round()}°',
      'Expo ${data.dominantAspect}',
      if (data.hasBera)
        'BERA ${data.beraRiskMax}/5'
      else if (isRateLimited)
        'Serveur saturé · 1 min'
      else
        'BERA indisponible',
    ];
    return parts.join(' · ');
  }
}
