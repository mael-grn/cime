// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:cime/utils/geo_utils.dart';

/// Pont natif Android gérant le Foreground Service de géolocalisation,
/// la notification live et la pilule persistante Android 16 (Live Updates).
class BackgroundActivityService {
  const BackgroundActivityService();

  static const MethodChannel _channel = MethodChannel(
    'dev.cime.cime/activity_tracking',
  );

  bool get _isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  bool get _isChannelReady {
    if (!_isSupported) return false;
    try {
      ServicesBinding.instance;
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Enregistre un callback invoqué lorsque l'utilisateur appuie sur
  /// « Pause / Reprendre » directement depuis la notification système.
  void setTogglePauseHandler(VoidCallback? onTogglePause) {
    if (!_isChannelReady) return;
    if (onTogglePause == null) {
      _channel.setMethodCallHandler(null);
      return;
    }
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onTogglePause') {
        onTogglePause();
      }
    });
  }

  /// Demande la permission `POST_NOTIFICATIONS` sur Android 13+ si nécessaire.
  Future<bool> ensureNotificationPermission() async {
    if (!_isChannelReady) return false;
    try {
      final granted = await _channel.invokeMethod<bool>(
        'requestNotificationPermission',
      );
      return granted ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<void> start({
    required Duration elapsed,
    required double distanceMeters,
    required double gainMeters,
    required double lossMeters,
    required double maxSpeedKmh,
    required bool isPaused,
  }) {
    return _invoke(
      'startTracking',
      elapsed: elapsed,
      distanceMeters: distanceMeters,
      gainMeters: gainMeters,
      lossMeters: lossMeters,
      maxSpeedKmh: maxSpeedKmh,
      isPaused: isPaused,
    );
  }

  Future<void> update({
    required Duration elapsed,
    required double distanceMeters,
    required double gainMeters,
    required double lossMeters,
    required double maxSpeedKmh,
    required bool isPaused,
  }) {
    return _invoke(
      'updateTracking',
      elapsed: elapsed,
      distanceMeters: distanceMeters,
      gainMeters: gainMeters,
      lossMeters: lossMeters,
      maxSpeedKmh: maxSpeedKmh,
      isPaused: isPaused,
    );
  }

  Future<void> stop() async {
    if (!_isChannelReady) return;
    try {
      await _channel.invokeMethod<void>('stopTracking');
    } on PlatformException {
      // Service déjà arrêté ou non disponible.
    } on MissingPluginException {
      // Environnement de test ou plateforme sans canal natif.
    }
  }

  Future<void> _invoke(
    String method, {
    required Duration elapsed,
    required double distanceMeters,
    required double gainMeters,
    required double lossMeters,
    required double maxSpeedKmh,
    required bool isPaused,
  }) async {
    if (!_isChannelReady) return;
    try {
      await _channel.invokeMethod<void>(
        method,
        <String, Object>{
          'elapsedMs': elapsed.inMilliseconds,
          'distanceText': GeoUtils.formatDistance(distanceMeters),
          'gainText': GeoUtils.formatElevation(gainMeters),
          'lossText': '-${lossMeters.round()} m',
          'maxSpeedText': '${maxSpeedKmh.toStringAsFixed(0)} km/h',
          'isPaused': isPaused,
        },
      );
    } on PlatformException {
      // Ne jamais bloquer l'enregistrement GPS si la notification échoue.
    } on MissingPluginException {
      // Environnement de test ou plateforme sans canal natif.
    }
  }
}
