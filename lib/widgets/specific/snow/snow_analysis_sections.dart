// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/models/snow_analysis_report.dart';
import 'package:cime/models/snow_timeline_event.dart';
import 'package:cime/widgets/generic/cime_grouped_column.dart';
import 'package:cime/widgets/specific/snow/snow_timeline_illustration.dart';

/// Construit la frise chronologique illustrée affichée dans `SnowAnalysisPage` :
/// date épurée à gauche (jour 3 lettres + grand numéro, sans ligne ni icône),
/// et à droite 4 sections groupées par évolution (titre, illustration sans fond,
/// neige/quantité compacte, puis raison).
abstract final class SnowAnalysisSections {
  static List<Widget> buildAll(BuildContext context, SnowAnalysisReport r) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);
    final secondaryText = AppColors.secondaryText(isDark);
    final p = r.finalProfile;
    final bera = r.bera;

    return <Widget>[
      // En-tête compact en 2 segments propres
      CimeGroupedColumn(
        itemPadding: EdgeInsets.zero,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            child: Row(
              children: <Widget>[
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: p.quality.color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    p.quality.label,
                    style: TextStyle(
                      fontSize: 17.5,
                      fontWeight: FontWeight.w700,
                      color: primaryText,
                    ),
                  ),
                ),
                Text(
                  p.depthCm >= r.config.bareSnowThresholdCm
                      ? '~${p.depthCm.round()} cm'
                      : 'Sol nu',
                  style: TextStyle(
                    fontSize: 17.5,
                    fontWeight: FontWeight.w700,
                    color: primaryText,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Text(
              '${r.elevationM.round()} m · Pente ${r.slopeDeg.round()}° · Expo ${r.aspectCardinal}'
              '${bera != null && bera.riskMax > 0 ? ' · BERA ${bera.massifName} ${bera.riskMax}/5' : ''}',
              style: TextStyle(
                fontSize: 13,
                color: secondaryText,
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 22),

      // Liste chronologique (plus récent en haut -> plus ancien en bas)
      for (var i = 0; i < r.timelineEvents.length; i++)
        _TimelineEventRow(
          event: r.timelineEvents[i],
          isLast: i == r.timelineEvents.length - 1,
          primaryText: primaryText,
          secondaryText: secondaryText,
        ),

      const SizedBox(height: 12),

      // Clause de sécurité terrain
      CimeGroupedColumn(
        itemPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        children: <Widget>[
          Text(
            'Aide à la décision uniquement — consultez toujours le BERA officiel, '
            'emportez DVA, pelle et sonde, et évaluez les conditions sur le terrain.',
            style: TextStyle(
              fontSize: 12.5,
              height: 1.45,
              color: secondaryText,
            ),
          ),
        ],
      ),
    ];
  }
}

final class _TimelineEventRow extends StatelessWidget {
  const _TimelineEventRow({
    required this.event,
    required this.isLast,
    required this.primaryText,
    required this.secondaryText,
  });

  final SnowTimelineEvent event;
  final bool isLast;
  final Color primaryText;
  final Color secondaryText;

  static const double _outerR = 24.0;
  static const double _innerR = 6.0;
  static const double _gap = 3.5;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 4 : 22),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // Date épurée à gauche, alignée avec le haut du groupe (sans ligne ni icône)
          SizedBox(
            width: 44,
            child: Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    event.weekdayShort,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.6,
                      color: secondaryText,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    event.dayNumber,
                    style: TextStyle(
                      fontSize: 22,
                      height: 1.05,
                      fontWeight: FontWeight.w700,
                      color: primaryText,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),

          // Groupe de 4 sections à droite
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // 1. Titre uniquement
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(_outerR),
                    bottom: Radius.circular(_innerR),
                  ),
                  child: CimeGroupedColumn(
                    outerRadius: _innerR,
                    innerRadius: _innerR,
                    itemPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 13,
                    ),
                    children: <Widget>[
                      Text(
                        event.title,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: primaryText,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: _gap),

                // 2. Illustration full rounded (style Material 3 Expressive)
                SnowTimelineIllustration(
                  event: event,
                  borderRadius: BorderRadius.circular(999),
                ),
                const SizedBox(height: _gap),

                // 3. Neige & quantité (marge verticale réduite) + 4. Raison
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(_innerR),
                    bottom: Radius.circular(_outerR),
                  ),
                  child: CimeGroupedColumn(
                    outerRadius: _innerR,
                    innerRadius: _innerR,
                    itemSpacing: _gap,
                    itemPadding: EdgeInsets.zero,
                    children: <Widget>[
                      // Section 3 : qualité + mise à jour quantité de neige
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                event.qualityAfter.label,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: primaryText,
                                ),
                              ),
                            ),
                            Text(
                              event.depthEvolutionLabel,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: secondaryText,
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Section 4 : raison / description
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        child: Text(
                          event.reason,
                          style: TextStyle(
                            fontSize: 13.5,
                            height: 1.45,
                            color: secondaryText,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
