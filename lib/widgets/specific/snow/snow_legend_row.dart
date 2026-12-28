// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';

/// Légende ultra-compacte de la couche de hauteur de neige (cm).
final class SnowLegendRow extends StatelessWidget {
  const SnowLegendRow({super.key});

  static const List<(Color, String)> _depthSteps = <(Color, String)>[
    (AppColors.snowDepth5, '5 cm'),
    (AppColors.snowDepth30, '30 cm'),
    (AppColors.snowDepth70, '70 cm'),
    (AppColors.snowDepth120, '120 cm'),
    (AppColors.snowDepth180, '180 cm'),
    (AppColors.snowDepth250, '250+ cm'),
  ];

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final step in _depthSteps) ...<Widget>[
            _LegendDot(color: step.$1, label: step.$2),
            const SizedBox(width: 7),
          ],
        ],
      ),
    );
  }
}

final class _LegendDot extends StatelessWidget {
  const _LegendDot({
    required this.color,
    required this.label,
  });

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 3),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: Theme.of(context).brightness == Brightness.dark
                ? AppColors.snowWhite
                : AppColors.inkBlack,
          ),
        ),
      ],
    );
  }
}
