// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:cime/enums/gps_accuracy_mode.dart';
import 'package:cime/exceptions/cime_exception.dart';
import 'package:cime/models/elevation_point.dart';

/// Service GPS optimisé batterie avec demande d'autorisation et dernier fix rapide.
class GpsService {
  const GpsService();

  Future<bool> hasPermission() async {
    final enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) return false;
    final permission = await Geolocator.checkPermission();
    return permission == LocationPermission.always ||
        permission == LocationPermission.whileInUse;
  }

  Future<void> ensurePermission() async {
    final enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) {
      throw const GpsPermissionException('Service GPS désactivé');
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw const GpsPermissionException('Autorisation GPS refusée');
    }
    if (permission == LocationPermission.deniedForever) {
      throw const GpsPermissionException(
        'Autorisation GPS bloquée dans les réglages',
      );
    }
  }

  Future<bool> openLocationSettings() => Geolocator.openAppSettings();

  /// Retourne instantanément la dernière position connue par l'OS si disponible.
  Future<ElevationPoint?> getLastKnownPoint() async {
    final pos = await Geolocator.getLastKnownPosition();
    return pos != null ? _toElevationPoint(pos) : null;
  }

  Future<ElevationPoint> getCurrentPoint() async {
    await ensurePermission();
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 10),
      ),
    );
    return _toElevationPoint(position);
  }

  Stream<ElevationPoint> watchPosition(GpsAccuracyMode mode) {
    final accuracy = switch (mode) {
      GpsAccuracyMode.eco => LocationAccuracy.medium,
      GpsAccuracyMode.balanced => LocationAccuracy.high,
      GpsAccuracyMode.high => LocationAccuracy.best,
    };
    final LocationSettings settings;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      final interval = switch (mode) {
        GpsAccuracyMode.eco => const Duration(seconds: 5),
        GpsAccuracyMode.balanced => const Duration(seconds: 3),
        GpsAccuracyMode.high => const Duration(seconds: 1),
      };
      settings = AndroidSettings(
        accuracy: accuracy,
        distanceFilter: mode.distanceFilterMeters,
        intervalDuration: interval,
      );
    } else {
      settings = LocationSettings(
        accuracy: accuracy,
        distanceFilter: mode.distanceFilterMeters,
      );
    }
    return Geolocator.getPositionStream(
      locationSettings: settings,
    ).map(_toElevationPoint);
  }

  ElevationPoint _toElevationPoint(Position position) {
    return ElevationPoint(
      lat: position.latitude,
      lng: position.longitude,
      elevationM: position.altitude,
      timestamp: position.timestamp,
    );
  }
}
