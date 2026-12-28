// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:ui' show Offset;
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:cime/models/track.dart';

/// Détecte la trace (activité ou GPX) visible la plus proche d'un tap écran (en pixels).
Track? hitTestVisibleTrack({
  required List<Track> tracks,
  required MapCamera camera,
  required LatLng tapLatLng,
  double thresholdPx = 22.0,
}) {
  if (tracks.isEmpty) return null;
  final tapPx = camera.latLngToScreenOffset(tapLatLng);

  Track? best;
  var bestDist = thresholdPx;

  for (final track in tracks) {
    if (track.isPoint || track.points.length < 2) continue;
    final d = _distanceToTrackPx(tapPx, track, camera);
    if (d <= bestDist) {
      bestDist = d;
      best = track;
    }
  }
  return best;
}

double _distanceToTrackPx(Offset tap, Track track, MapCamera camera) {
  final pts = track.points;
  var minDist = double.infinity;
  var prev = camera.latLngToScreenOffset(LatLng(pts.first.lat, pts.first.lng));
  for (var i = 1; i < pts.length; i++) {
    final cur = camera.latLngToScreenOffset(LatLng(pts[i].lat, pts[i].lng));
    final d = _distanceToSegment(tap, prev, cur);
    if (d < minDist) minDist = d;
    prev = cur;
  }
  return minDist;
}

double _distanceToSegment(Offset p, Offset a, Offset b) {
  final ab = b - a;
  final lenSq = ab.dx * ab.dx + ab.dy * ab.dy;
  if (lenSq <= 0.0001) return (p - a).distance;
  final t = (((p.dx - a.dx) * ab.dx + (p.dy - a.dy) * ab.dy) / lenSq)
      .clamp(0.0, 1.0);
  final proj = Offset(a.dx + ab.dx * t, a.dy + ab.dy * t);
  return (p - proj).distance;
}
