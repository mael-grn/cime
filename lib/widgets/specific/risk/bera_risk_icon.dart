// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';

/// Pictogramme officiel BERA / EAWS pour les risques d'avalanche 4 (Fort) et 5 (Extrême).
final class BeraRiskIcon extends StatelessWidget {
  const BeraRiskIcon({
    super.key,
    required this.riskScale,
    this.size = 48,
  });

  final int riskScale;
  final double size;

  @override
  Widget build(BuildContext context) {
    final asset = riskScale >= 5
        ? 'assets/images/bera_risk_5.png'
        : 'assets/images/bera_risk_4.png';
    return SizedBox(
      width: size * 1.38,
      height: size,
      child: Image.asset(
        asset,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
      ),
    );
  }
}
