// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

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

  /// Vibration forte et texturée pour le retour de vitesse en descente
  /// (`level` : 1 = léger, 2 = moyen, 3 = fort) via `VibrationEffect.createWaveform`.
  static void speedPulse(int level) {
    if (!enabled) return;
    final clamped = level.clamp(1, 3);
    _channel
        .invokeMethod<bool>('speedPulse', <String, int>{'level': clamped})
        .then((handled) {
          if (handled != true && enabled) {
            HapticFeedback.vibrate();
          }
        })
        .catchError((Object _) {
          if (enabled) HapticFeedback.vibrate();
        });
  }

  /// Démarre la vibration continue fluide proportionnelle aux G encaissés
  /// (avec zone morte logique `deadzoneG` pour éviter toute vibration au repos).
  static void startGForceHaptics({
    required double maxG,
    double deadzoneG = 1.25,
  }) {
    if (!enabled) return;
    _channel
        .invokeMethod<bool>('startGForceHaptics', <String, double>{
          'maxG': maxG,
          'deadzoneG': deadzoneG,
        })
        .catchError((Object _) => false);
  }

  /// Arrête immédiatement le suivi accéléromètre et la vibration continue G.
  static void stopGForceHaptics() {
    _channel
        .invokeMethod<bool>('stopGForceHaptics')
        .catchError((Object _) => false);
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
