// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

/// Point GPS immuable avec altitude et horodatage optionnels.
final class ElevationPoint {
  const ElevationPoint({
    required this.lat,
    required this.lng,
    this.elevationM,
    this.timestamp,
  });

  final double lat;
  final double lng;
  final double? elevationM;
  final DateTime? timestamp;

  factory ElevationPoint.fromMap(Map<String, Object?> map) {
    final rawTime = map['timestamp'];
    return ElevationPoint(
      lat: (map['lat'] as num).toDouble(),
      lng: (map['lng'] as num).toDouble(),
      elevationM: (map['elevationM'] as num?)?.toDouble(),
      timestamp: rawTime is String ? DateTime.tryParse(rawTime) : null,
    );
  }

  Map<String, Object?> toMap() => <String, Object?>{
        'lat': lat,
        'lng': lng,
        'elevationM': elevationM,
        'timestamp': timestamp?.toIso8601String(),
      };
}
