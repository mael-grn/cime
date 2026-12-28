// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

/// Résultat immuable de recherche géographique (IGN Géoplateforme ou trace locale).
final class SearchPlace {
  const SearchPlace({
    required this.name,
    required this.subtitle,
    required this.lat,
    required this.lng,
    this.kind,
    this.isLocalTrack = false,
  });

  final String name;
  final String subtitle;
  final double lat;
  final double lng;
  final String? kind;
  final bool isLocalTrack;

  static SearchPlace? tryFromIgnJson(Object? raw) {
    if (raw is! Map<Object?, Object?>) return null;
    final x = raw['x'];
    final y = raw['y'];
    if (x is! num || y is! num) return null;

    final fulltext = raw['fulltext'] as String?;
    final city = raw['city'] as String?;
    final rawKind = raw['kind'] as String?;
    final poiType = raw['poiType'];
    final firstPoiType = poiType is List<Object?> &&
            poiType.isNotEmpty &&
            poiType.first is String
        ? poiType.first as String
        : null;
    final kind = (rawKind != null && rawKind.trim().isNotEmpty)
        ? rawKind.trim()
        : firstPoiType?.trim();

    final names = raw['names'];
    final firstName =
        names is List<Object?> && names.isNotEmpty && names.first is String
            ? names.first as String
            : null;

    final title = (firstName ?? fulltext ?? city ?? '').trim();
    if (title.isEmpty) return null;

    final subtitleParts = <String>[
      if (kind != null && kind.isNotEmpty) kind,
      if (city != null && city.isNotEmpty && city != title) city,
    ];
    final subtitle = subtitleParts.isNotEmpty
        ? subtitleParts.join(' · ')
        : (fulltext ?? '');

    return SearchPlace(
      name: title,
      subtitle: subtitle,
      lat: y.toDouble(),
      lng: x.toDouble(),
      kind: kind,
    );
  }
}
