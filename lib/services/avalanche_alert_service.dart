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

  /// Enregistre un callback invoqué quand l'alerte plein écran s'arrête
  /// (action utilisateur « ARRÊTER » ou expiration automatique).
  void setOnAlertStoppedHandler(VoidCallback? onStopped) {
    if (!_isChannelReady) return;
    if (onStopped == null) {
      _channel.setMethodCallHandler(null);
      return;
    }
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onAlertStopped') {
        onStopped();
      }
    });
  }

  /// Déclenche l'alerte plein écran (même écran éteint), le son moderne,
  /// la longue vibration et laisse une notification récapitulative à l'arrêt.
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
          'metrics': event.metricsSummary,
          'message': event.alertMessage,
          'riskScale': event.estimatedScale,
        },
      );
    } on PlatformException {
      await _fallbackVibrate();
    } on MissingPluginException {
      await _fallbackVibrate();
    }
  }

  /// Indique si Android autorise l'affichage plein écran sur l'écran verrouillé (Android 14+).
  Future<bool> canUseFullScreenIntent() async {
    if (!_isChannelReady) return true;
    try {
      return await _channel.invokeMethod<bool>('canUseFullScreenIntent') ?? true;
    } on PlatformException {
      return true;
    } on MissingPluginException {
      return true;
    }
  }

  /// Ouvre les réglages système Android pour autoriser les alertes plein écran.
  Future<void> openFullScreenIntentSettings() async {
    if (!_isChannelReady) return;
    try {
      await _channel.invokeMethod<bool>('openFullScreenIntentSettings');
    } on PlatformException {
      // Ignorer.
    } on MissingPluginException {
      // Ignorer.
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
