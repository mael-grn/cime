// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:cime/controllers/settings_controller.dart';
import 'package:cime/controllers/track_controller.dart';
import 'package:cime/models/grid_sector.dart';
import 'package:cime/models/offline_outing.dart';
import 'package:cime/services/gps_service.dart';
import 'package:cime/services/gpx_service.dart';

void main() {
  test('OfflineOuting.containsPoint détecte précisément les points couverts', () {
    final chamonix = GridSector.fromLatLng(const LatLng(45.9237, 6.8694));
    final now = DateTime.now();
    final outing = OfflineOuting(
      id: 'out_1',
      trackId: 'trk_1',
      trackName: 'Chamonix',
      outingDate: DateTime(now.year, now.month, now.day),
      expiresAt: DateTime(now.year, now.month, now.day + 2),
      sectors: <GridSector>[chamonix],
    );

    expect(outing.isReady, isTrue);
    expect(outing.isExpired, isFalse);
    expect(outing.containsPoint(45.9237, 6.8694), isTrue);
    // Point à Grenoble : hors secteur
    expect(outing.containsPoint(45.1885, 5.7245), isFalse);
  });

  test('TrackController déclenche la suppression en cascade des sorties', () async {
    final deletedIds = <String>[];
    final ctrl = TrackController(
      gpxService: const GpxService(),
      gpsService: const GpsService(),
      onTracksDeleted: (ids) async => deletedIds.addAll(ids),
    );

    final pt = ctrl.addPoint(name: 'Refuge', lat: 45.92, lng: 6.87);
    ctrl.removeTrack(pt.id);

    expect(deletedIds, contains(pt.id));
    expect(ctrl.tracks.any((t) => t.id == pt.id), isFalse);
  });

  test('TrackController.removeFolders propage les traces supprimées', () async {
    final deletedIds = <String>[];
    final ctrl = TrackController(
      gpxService: const GpxService(),
      gpsService: const GpsService(),
      onTracksDeleted: (ids) async => deletedIds.addAll(ids),
    );

    final folder = ctrl.createFolder('Vanoise');
    expect(folder, isNotNull);
    ctrl.openFolder(folder!.id);
    final pt = ctrl.addPoint(name: 'Col', lat: 45.4, lng: 6.8);

    ctrl.removeFolders(<String>[folder.id]);

    expect(deletedIds, contains(pt.id));
    expect(ctrl.folders, isEmpty);
    expect(ctrl.currentFolderId, isNull);
  });

  test('SettingsController.resetToDefaults réinitialise tous les champs', () async {
    final ctrl = SettingsController();
    ctrl.setGForceHapticsEnabled(true);
    ctrl.setGForceMaxG(3.5);
    ctrl.setSpeedHapticThresholds(low: 20, mid: 40, high: 70);
    ctrl.setCacheLimitMb(1024);

    await ctrl.resetToDefaults();

    expect(ctrl.speedHapticsEnabled, isFalse);
    expect(ctrl.gForceHapticsEnabled, isFalse);
    expect(ctrl.gForceMaxG, 2.5);
    expect(ctrl.speedHapticLowKmh, 15);
    expect(ctrl.speedHapticMidKmh, 35);
    expect(ctrl.speedHapticHighKmh, 55);
    expect(ctrl.cacheLimitMb, 300);
  });
}
