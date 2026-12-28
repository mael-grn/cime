// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

/// Format d'affichage des coordonnées géographiques (bulles carte, détails de points).
enum CoordinateFormat {
  decimalDegrees(
    label: 'Degrés décimaux',
    shortLabel: 'DD',
    example: '45.8326°, 6.8652°',
  ),
  dms(
    label: 'Degrés Minutes Secondes',
    shortLabel: 'DMS',
    example: '45°49\'57"N 6°51\'55"E',
  );

  const CoordinateFormat({
    required this.label,
    required this.shortLabel,
    required this.example,
  });

  final String label;
  final String shortLabel;
  final String example;
}
