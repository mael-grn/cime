import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:cime/models/avalanche_alert_event.dart';

/// Passerelle native dédiée aux alertes avalanche (son d'alarme dédié,
/// longue vibration haute intensité et notification prioritaire Android).
class AvalancheAlertService {
  const AvalancheAlertService();

  static const MethodChannel _channel = MethodChannel(
    'dev.cime.cime/avalanche_alert',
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

  /// Déclenche le son dédié, la longue vibration et la notification prioritaire.
  Future<void> triggerAlert(AvalancheAlertEvent event) async {
    if (!_isChannelReady) {
      await _fallbackVibrate();
      return;
    }
    try {
      await _channel.invokeMethod<bool>(
        'triggerAlert',
        <String, Object>{
          'title': event.title,
          'body': event.notificationBody,
          'riskScale': event.estimatedScale,
        },
      );
    } on PlatformException {
      await _fallbackVibrate();
    } on MissingPluginException {
      await _fallbackVibrate();
    }
  }

  /// Joue un aperçu du son dédié et de la longue vibration (depuis les réglages).
  Future<void> previewAlert() async {
    if (!_isChannelReady) {
      await _fallbackVibrate();
      return;
    }
    try {
      await _channel.invokeMethod<bool>('previewAlert');
    } on PlatformException {
      await _fallbackVibrate();
    } on MissingPluginException {
      await _fallbackVibrate();
    }
  }

  /// Arrête immédiatement le son, la vibration et efface la notification d'alerte.
  Future<void> stopAlert() async {
    if (!_isChannelReady) return;
    try {
      await _channel.invokeMethod<bool>('stopAlert');
    } on PlatformException {
      // Ignorer si indisponible.
    } on MissingPluginException {
      // Ignorer hors plateforme native.
    }
  }

  Future<void> _fallbackVibrate() async {
    try {
      await HapticFeedback.vibrate();
    } catch (_) {}
  }
}
