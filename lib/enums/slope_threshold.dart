// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';

/// Seuils d'inclinaison de pente IGN pour l'évaluation du risque avalanche.
enum SlopeThreshold {
  deg30(degrees: 30, label: '30°', color: AppColors.slope30),
  deg35(degrees: 35, label: '35°', color: AppColors.slope35),
  deg40(degrees: 40, label: '40°', color: AppColors.slope40),
  deg45(degrees: 45, label: '45°', color: AppColors.slope45);

  const SlopeThreshold({
    required this.degrees,
    required this.label,
    required this.color,
  });

  final int degrees;
  final String label;
  final Color color;
}
