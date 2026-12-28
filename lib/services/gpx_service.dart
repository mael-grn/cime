// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter/foundation.dart';
import 'package:xml/xml.dart';
import 'package:cime/exceptions/cime_exception.dart';
import 'package:cime/models/elevation_point.dart';
import 'package:cime/models/track.dart';
import 'package:cime/models/waypoint.dart';
import 'package:cime/utils/geo_utils.dart';

/// Parseur et exporteur GPX 1.1 exécuté hors du thread UI (`compute`).
final class GpxService {
  const GpxService();

  Future<Track> parseGpx(String xmlContent, {required String id}) {
    return compute(_parseGpxIsolate, _GpxParseInput(xmlContent: xmlContent, id: id));
  }

  String exportGpx(Track track) {
    final builder = XmlBuilder();
    builder.processing('xml', 'version="1.0" encoding="UTF-8"');
    builder.element(
      'gpx',
      attributes: const <String, String>{
        'version': '1.1',
        'creator': 'CIME',
        'xmlns': 'http://www.topografix.com/GPX/1/1',
      },
      nest: () {
        for (final wpt in track.waypoints) {
          builder.element(
            'wpt',
            attributes: <String, String>{
              'lat': wpt.lat.toString(),
              'lon': wpt.lng.toString(),
            },
            nest: () {
              builder.element('name', nest: wpt.name);
              final ele = wpt.elevationM;
              if (ele != null) {
                builder.element('ele', nest: ele.toStringAsFixed(1));
              }
            },
          );
        }
        builder.element(
          'trk',
          nest: () {
            builder.element('name', nest: track.name);
            builder.element(
              'trkseg',
              nest: () {
                for (final pt in track.points) {
                  builder.element(
                    'trkpt',
                    attributes: <String, String>{
                      'lat': pt.lat.toString(),
                      'lon': pt.lng.toString(),
                    },
                    nest: () {
                      final ele = pt.elevationM;
                      if (ele != null) {
                        builder.element('ele', nest: ele.toStringAsFixed(1));
                      }
                      final time = pt.timestamp;
                      if (time != null) {
                        builder.element('time', nest: time.toUtc().toIso8601String());
                      }
                    },
                  );
                }
              },
            );
          },
        );
      },
    );
    return builder.buildDocument().toXmlString(pretty: true);
  }
}

final class _GpxParseInput {
  const _GpxParseInput({required this.xmlContent, required this.id});

  final String xmlContent;
  final String id;
}

Track _parseGpxIsolate(_GpxParseInput input) {
  try {
    final doc = XmlDocument.parse(input.xmlContent);
    final trkName =
        doc.findAllElements('trk').firstOrNull?.getElement('name');
    final nameElement = trkName ?? doc.findAllElements('name').firstOrNull;
    final trackName = nameElement?.innerText.trim().isNotEmpty == true
        ? nameElement?.innerText.trim() ?? 'Trace GPX'
        : 'Trace GPX';

    final points = <ElevationPoint>[];
    for (final trkpt in doc.findAllElements('trkpt')) {
      final latStr = trkpt.getAttribute('lat');
      final lonStr = trkpt.getAttribute('lon');
      if (latStr == null || lonStr == null) continue;

      final lat = double.tryParse(latStr);
      final lng = double.tryParse(lonStr);
      if (lat == null || lng == null) continue;

      final eleText = trkpt.getElement('ele')?.innerText.trim();
      final timeText = trkpt.getElement('time')?.innerText.trim();

      points.add(
        ElevationPoint(
          lat: lat,
          lng: lng,
          elevationM: eleText != null ? double.tryParse(eleText) : null,
          timestamp: timeText != null ? DateTime.tryParse(timeText) : null,
        ),
      );
    }

    final waypoints = <Waypoint>[];
    var wptIdx = 0;
    for (final wpt in doc.findAllElements('wpt')) {
      final lat = double.tryParse(wpt.getAttribute('lat') ?? '');
      final lng = double.tryParse(wpt.getAttribute('lon') ?? '');
      if (lat == null || lng == null) continue;
      final eleText = wpt.getElement('ele')?.innerText.trim();
      waypoints.add(
        Waypoint(
          id: '${input.id}_wpt_${wptIdx++}',
          name: wpt.getElement('name')?.innerText.trim() ?? 'Point',
          lat: lat,
          lng: lng,
          elevationM: eleText != null ? double.tryParse(eleText) : null,
        ),
      );
    }

    final stats = GeoUtils.computeStats(points);
    return Track(
      id: input.id,
      name: trackName,
      points: points,
      waypoints: waypoints,
      createdAt: DateTime.now(),
      distanceMeters: stats.distanceMeters,
      elevationGainMeters: stats.elevationGainMeters,
      elevationLossMeters: stats.elevationLossMeters,
    );
  } catch (e) {
    throw GpxParseException('Fichier GPX invalide', e);
  }
}
