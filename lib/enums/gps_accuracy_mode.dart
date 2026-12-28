// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

/// Modes d'échantillonnage GPS pour optimiser la batterie en montagne.
enum GpsAccuracyMode {
  eco(label: 'Éco', distanceFilterMeters: 25),
  balanced(label: 'Équilibré', distanceFilterMeters: 10),
  high(label: 'Précis', distanceFilterMeters: 3);

  const GpsAccuracyMode({
    required this.label,
    required this.distanceFilterMeters,
  });

  final String label;
  final int distanceFilterMeters;
}
