// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:cime/controllers/track_controller.dart';
import 'package:cime/enums/gps_accuracy_mode.dart';
import 'package:cime/models/elevation_point.dart';
import 'package:cime/services/gps_service.dart';
import 'package:cime/services/gpx_service.dart';

final class _FakeGpsService extends GpsService {
  const _FakeGpsService();

  @override
  Future<void> ensurePermission() async {}

  @override
  Stream<ElevationPoint> watchPosition(GpsAccuracyMode mode) {
    return const Stream<ElevationPoint>.empty();
  }
}

void main() {
  test('TrackController démarre sans aucune trace ni dossier par défaut', () {
    final controller = TrackController(
      gpxService: const GpxService(),
      gpsService: const _FakeGpsService(),
    );

    expect(controller.tracks, isEmpty);
    expect(controller.folders, isEmpty);
    expect(controller.pinnedIds, isEmpty);

    controller.dispose();
  });

  test('TrackController mesure distance, D+, D- et vitesse max en temps réel',
      () async {
    final controller = TrackController(
      gpxService: const GpxService(),
      gpsService: const _FakeGpsService(),
    );

    await controller.startRecording();
    expect(controller.isRecording, isTrue);

    final t0 = DateTime(2026, 2, 14, 9, 0, 0);
    controller.recordPoint(
      ElevationPoint(lat: 45.9200, lng: 6.8700, elevationM: 1800, timestamp: t0),
    );
    controller.recordPoint(
      ElevationPoint(
        lat: 45.9210,
        lng: 6.8700,
        elevationM: 1850,
        timestamp: t0.add(const Duration(seconds: 10)),
      ),
    );
    controller.recordPoint(
      ElevationPoint(
        lat: 45.9220,
        lng: 6.8700,
        elevationM: 1820,
        timestamp: t0.add(const Duration(seconds: 20)),
      ),
    );

    expect(controller.recordingDistanceMeters, closeTo(222.4, 5.0));
    expect(controller.recordingGainMeters, 50);
    expect(controller.recordingLossMeters, 30);
    expect(controller.recordingMaxSpeedKmh, closeTo(40.0, 2.0));

    // En pause, les nouveaux points GPS sont ignorés
    controller.togglePause();
    expect(controller.isPaused, isTrue);
    controller.recordPoint(
      ElevationPoint(
        lat: 45.9300,
        lng: 6.8700,
        elevationM: 2200,
        timestamp: t0.add(const Duration(seconds: 30)),
      ),
    );
    expect(controller.recordingGainMeters, 50);

    final saved = controller.stopRecording(name: 'Test ski');
    expect(saved, isNotNull);
    expect(saved?.name, 'Test ski');
    expect(controller.isRecording, isFalse);

    controller.dispose();
  });

  test('TrackController sauvegarde un point géographique dans les traces', () {
    final controller = TrackController(
      gpxService: const GpxService(),
      gpsService: const _FakeGpsService(),
    );

    final pt = controller.addPoint(
      name: 'Refuge du Goûter',
      lat: 45.8511,
      lng: 6.8306,
    );

    expect(pt.isPoint, isTrue);
    expect(pt.name, 'Refuge du Goûter');
    expect(pt.points.length, 1);
    expect(pt.points.first.lat, 45.8511);
    expect(pt.points.first.lng, 6.8306);
    expect(controller.tracks.first.id, pt.id);

    controller.dispose();
  });
}
