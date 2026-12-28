// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:cime/models/grid_sector.dart';

/// Sortie hors-ligne préparée pour un élément de la Bibliothèque (point, tracé,
/// activité ou station). Expire et se supprime automatiquement le sur-lendemain
/// de [outingDate].
final class OfflineOuting {
  const OfflineOuting({
    required this.id,
    required this.trackId,
    required this.trackName,
    required this.outingDate,
    required this.expiresAt,
    required this.sectors,
    this.isDownloading = false,
    this.isPaused = false,
    this.progress = 1.0,
    this.statusText = '',
    this.sizeBytes = 0,
  });

  final String id;
  final String trackId;
  final String trackName;

  /// Date locale de la sortie (minuit local).
  final DateTime outingDate;

  /// Date limite d'auto-suppression : sur-lendemain de [outingDate] à 00:00.
  final DateTime expiresAt;
  final List<GridSector> sectors;
  final bool isDownloading;
  final bool isPaused;
  final double progress;
  final String statusText;
  final int sizeBytes;

  bool get isReady => !isDownloading && !isPaused;

  bool get isExpired =>
      (!isDownloading || isPaused) && DateTime.now().isAfter(expiresAt);

  /// Indique si le point `(lat, lng)` se trouve dans l'un des secteurs téléchargés.
  bool containsPoint(double lat, double lng) {
    for (final s in sectors) {
      final b = s.bounds;
      if (lat >= b.minLat &&
          lat <= b.maxLat &&
          lng >= b.minLng &&
          lng <= b.maxLng) {
        return true;
      }
    }
    return false;
  }

  OfflineOuting copyWith({
    bool? isDownloading,
    bool? isPaused,
    double? progress,
    String? statusText,
    int? sizeBytes,
  }) {
    return OfflineOuting(
      id: id,
      trackId: trackId,
      trackName: trackName,
      outingDate: outingDate,
      expiresAt: expiresAt,
      sectors: sectors,
      isDownloading: isDownloading ?? this.isDownloading,
      isPaused: isPaused ?? this.isPaused,
      progress: progress ?? this.progress,
      statusText: statusText ?? this.statusText,
      sizeBytes: sizeBytes ?? this.sizeBytes,
    );
  }
}
