// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

/// Système d'unités utilisé pour afficher distances, altitudes et vitesses.
enum UnitSystem {
  metric(label: 'Métrique', shortLabel: 'km, m'),
  imperial(label: 'Impérial', shortLabel: 'mi, ft');

  const UnitSystem({
    required this.label,
    required this.shortLabel,
  });

  final String label;
  final String shortLabel;
}
