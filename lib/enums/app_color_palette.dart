// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

/// Palettes d'accentuation disponibles dans Cime (adaptées clair et sombre).
enum AppColorPalette {
  glacier('Glacier'),
  granit('Granit'),
  sauge('Sauge'),
  alpenglow('Alpenglow'),
  ocre('Ocre'),
  materialYou('Material You');

  const AppColorPalette(this.label);

  final String label;
}
