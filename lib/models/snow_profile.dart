// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:cime/enums/snow_quality.dart';
import 'package:cime/models/bera_bulletin.dart';

/// État estimé du manteau neigeux pour une pente virtuelle ou un point donné.
final class SnowProfile {
  const SnowProfile({
    required this.depthCm,
    required this.sweMm,
    required this.quality,
    required this.surfaceTempC,
    required this.liquidWaterMm,
    required this.recentSnowCm,
  });

  static const SnowProfile bare = SnowProfile(
    depthCm: 0.0,
    sweMm: 0.0,
    quality: SnowQuality.bare,
    surfaceTempC: 0.0,
    liquidWaterMm: 0.0,
    recentSnowCm: 0.0,
  );

  final double depthCm;
  final double sweMm;
  final SnowQuality quality;
  final double surfaceTempC;
  final double liquidWaterMm;
  final double recentSnowCm;
}

/// Estimation ponctuelle retournée lors d'un appui long sur la carte.
final class SnowPointEstimate {
  const SnowPointEstimate({
    required this.lat,
    required this.lng,
    required this.elevationM,
    required this.slopeDeg,
    required this.aspectDeg,
    required this.profile,
    this.bera,
    this.isOfflinePack = false,
  });

  final double lat;
  final double lng;
  final double elevationM;
  final double slopeDeg;
  final double aspectDeg;
  final SnowProfile profile;
  final BeraBulletin? bera;
  final bool isOfflinePack;

  String get aspectCardinal {
    const labels = <String>['N', 'NE', 'E', 'SE', 'S', 'SO', 'O', 'NO'];
    final idx = ((aspectDeg % 360 + 360) % 360 + 22.5) ~/ 45 % 8;
    return labels[idx];
  }
}
