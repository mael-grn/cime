// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:cime/core/config/ign_config.dart';

/// Couches cartographiques supportées (extensible à d'autres sources libres).
enum LayerType {
  planIgn(
    id: IgnConfig.planIgnLayer,
    label: 'Plan IGN',
    format: 'image/png',
    isOverlay: false,
  ),
  ortho(
    id: IgnConfig.orthoLayer,
    label: 'Satellite',
    format: 'image/jpeg',
    isOverlay: false,
  ),
  slopes(
    id: IgnConfig.slopesLayer,
    label: 'Pentes',
    format: 'image/png',
    isOverlay: true,
  ),
  winterRoutes(
    id: IgnConfig.winterRoutesLayer,
    label: 'Traces ski',
    format: 'image/png',
    isOverlay: true,
  ),
  skiResorts(
    id: IgnConfig.openSnowMapLayer,
    label: 'Stations & pistes',
    format: 'image/png',
    isOverlay: true,
  );

  const LayerType({
    required this.id,
    required this.label,
    required this.format,
    required this.isOverlay,
  });

  final String id;
  final String label;
  final String format;
  final bool isOverlay;
}
