import 'package:flutter/services.dart';

/// Passerelle haptique centralisée, synchronisée avec `SettingsController`.
/// Permet d'activer ou désactiver globalement les vibrations sur toute l'app.
abstract final class CimeHaptics {
  static bool enabled = true;
  static const MethodChannel _channel = MethodChannel('dev.cime.cime/haptics');

  static void selection() {
    if (enabled) HapticFeedback.selectionClick();
  }

  static void light() {
    if (enabled) HapticFeedback.lightImpact();
  }

  static void medium() {
    if (enabled) HapticFeedback.mediumImpact();
  }

  static void heavy() {
    if (enabled) HapticFeedback.heavyImpact();
  }

  /// Retour haptique en deux temps à l'activation d'un toggle :
  /// impulsion légère au départ suivie d'un verrouillage plus franc à l'arrivée.
  static Future<void> toggleOn() async {
    if (!enabled) return;
    HapticFeedback.lightImpact();
    await Future<void>.delayed(const Duration(milliseconds: 75));
    if (enabled) {
      HapticFeedback.mediumImpact();
    }
  }

  /// Retour haptique léger et discret à la désactivation d'un toggle.
  static void toggleOff() {
    if (enabled) HapticFeedback.selectionClick();
  }

  /// Cran haptique continu pour slider : utilise l'amplitude analogique native
  /// Android (`PRIMITIVE_TICK` / `createOneShot` 1..255) pour une vraie
  /// progressivité sans palier, avec repli `HapticFeedback` hors Android.
  static void sliderTick(double ratio) {
    if (!enabled) return;
    final clamped = ratio.clamp(0.0, 1.0);
    _channel
        .invokeMethod<bool>('progressiveTick', <String, double>{
          'ratio': clamped,
        })
        .then((handled) {
          if (handled != true && enabled) {
            _fallbackSliderTick(clamped);
          }
        })
        .catchError((Object _) {
          if (enabled) _fallbackSliderTick(clamped);
        });
  }

  static void _fallbackSliderTick(double ratio) {
    if (ratio < 0.30) {
      HapticFeedback.selectionClick();
    } else if (ratio < 0.62) {
      HapticFeedback.lightImpact();
    } else if (ratio < 0.88) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.heavyImpact();
    }
  }
}
