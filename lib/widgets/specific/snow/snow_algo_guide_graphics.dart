// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';

/// Schéma visuel minimaliste du pipeline de calcul de l'algorithme V4.
final class SnowPipelineDiagram extends StatelessWidget {
  const SnowPipelineDiagram({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);
    final secondaryText = AppColors.secondaryText(isDark);
    final chipBg = isDark
        ? Colors.white.withValues(alpha: 0.06)
        : Colors.black.withValues(alpha: 0.04);

    const steps = <(IconData, String, String)>[
      (Icons.cloud_outlined, '1. Collecte', 'Météo horaire + MNT 360°'),
      (Icons.calculate_outlined, '2. Simulation', 'Bilan heure par heure'),
      (Icons.tune_rounded, '3. Recalage', 'Nivôses terrain (PAVA)'),
      (Icons.check_circle_outline_rounded, '4. Décision', 'Qualité + croisement BERA'),
    ];

    return Column(
      children: <Widget>[
        for (var i = 0; i < steps.length; i++) ...<Widget>[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: chipBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: <Widget>[
                Icon(steps[i].$1, size: 18, color: primaryText),
                const SizedBox(width: 10),
                Text(
                  steps[i].$2,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: primaryText,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    steps[i].$3,
                    textAlign: TextAlign.right,
                    style: TextStyle(fontSize: 12.5, color: secondaryText),
                  ),
                ),
              ],
            ),
          ),
          if (i < steps.length - 1)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Icon(
                Icons.arrow_downward_rounded,
                size: 14,
                color: secondaryText.withValues(alpha: 0.6),
              ),
            ),
        ],
      ],
    );
  }
}
