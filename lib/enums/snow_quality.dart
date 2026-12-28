// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';

/// Qualité estimée de la neige en surface (typologie ski de rando V4).
enum SnowQuality {
  bare(
    label: 'Sol nu',
    shortLabel: 'Nu',
    color: Colors.transparent,
    r: 0,
    g: 0,
    b: 0,
    a: 0,
  ),
  powder(
    label: 'Poudre fraîche',
    shortLabel: 'Poudre',
    color: AppColors.snowQualityPowder,
    r: 56,
    g: 189,
    b: 248,
    a: 185,
  ),
  settled(
    label: 'Froide tassée',
    shortLabel: 'Tassée',
    color: AppColors.snowQualitySettled,
    r: 96,
    g: 165,
    b: 250,
    a: 185,
  ),
  windPacked(
    label: 'Neige ventée',
    shortLabel: 'Ventée',
    color: AppColors.snowQualityPacked,
    r: 99,
    g: 102,
    b: 241,
    a: 185,
  ),
  hardFrozen(
    label: 'Dure / gelée',
    shortLabel: 'Dure',
    color: AppColors.snowQualityHardFrozen,
    r: 129,
    g: 140,
    b: 248,
    a: 185,
  ),
  crust(
    label: 'Croûte regel',
    shortLabel: 'Croûte',
    color: AppColors.snowQualityCrust,
    r: 168,
    g: 85,
    b: 247,
    a: 185,
  ),
  springCorn(
    label: 'Moquette',
    shortLabel: 'Moquette',
    color: AppColors.snowQualitySpring,
    r: 16,
    g: 185,
    b: 129,
    a: 185,
  ),
  wet(
    label: 'Neige humide',
    shortLabel: 'Humide',
    color: AppColors.snowQualityWet,
    r: 245,
    g: 158,
    b: 11,
    a: 185,
  );

  const SnowQuality({
    required this.label,
    required this.shortLabel,
    required this.color,
    required this.r,
    required this.g,
    required this.b,
    required this.a,
  });

  final String label;
  final String shortLabel;
  final Color color;
  final int r;
  final int g;
  final int b;
  final int a;
}
