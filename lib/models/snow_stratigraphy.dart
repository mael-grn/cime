// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

/// Type physique d'une strate du manteau neigeux (modèle stratigraphique V4).
enum SnowLayerType {
  freshPowder('Poudre / neige récente'),
  windSlab('Plaque / neige ventée'),
  refrozenCrust('Croûte de regel'),
  facetedWeakLayer('Couche fragile (faces planes)'),
  wetIsothermal('Neige humide / isotherme'),
  settledBase('Fond tassé / ancien');

  const SnowLayerType(this.label);
  final String label;
}

/// Strate individuelle du manteau neigeux (de la surface vers le sol).
final class SnowStratigraphyLayer {
  const SnowStratigraphyLayer({
    required this.type,
    required this.thicknessCm,
    required this.densityKgM3,
  });

  final SnowLayerType type;
  final double thicknessCm;
  final double densityKgM3;
}

/// Synthèse stratigraphique V4 (couches enfouies, portance et humidification profonde).
final class SnowStratigraphySummary {
  const SnowStratigraphySummary({
    required this.layers,
    required this.hasBuriedWeakLayer,
    required this.hasBuriedCrust,
    required this.isDeeplyIsothermal,
    required this.skiPortanceLabel,
  });

  static const SnowStratigraphySummary empty = SnowStratigraphySummary(
    layers: <SnowStratigraphyLayer>[],
    hasBuriedWeakLayer: false,
    hasBuriedCrust: false,
    isDeeplyIsothermal: false,
    skiPortanceLabel: 'Sol nu',
  );

  final List<SnowStratigraphyLayer> layers;
  final bool hasBuriedWeakLayer;
  final bool hasBuriedCrust;
  final bool isDeeplyIsothermal;
  final String skiPortanceLabel;
}
