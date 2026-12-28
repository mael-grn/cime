// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

/// Point d'intérêt montagne immuable (col, sommet, refuge, passage clé).
final class Waypoint {
  const Waypoint({
    required this.id,
    required this.name,
    required this.lat,
    required this.lng,
    this.elevationM,
    this.note,
  });

  final String id;
  final String name;
  final double lat;
  final double lng;
  final double? elevationM;
  final String? note;

  factory Waypoint.fromMap(Map<String, Object?> map) {
    return Waypoint(
      id: map['id'] as String,
      name: map['name'] as String,
      lat: (map['lat'] as num).toDouble(),
      lng: (map['lng'] as num).toDouble(),
      elevationM: (map['elevationM'] as num?)?.toDouble(),
      note: map['note'] as String?,
    );
  }

  Map<String, Object?> toMap() => <String, Object?>{
        'id': id,
        'name': name,
        'lat': lat,
        'lng': lng,
        'elevationM': elevationM,
        'note': note,
      };
}
