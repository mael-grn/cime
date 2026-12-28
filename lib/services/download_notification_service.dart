// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:io';
import 'package:flutter/services.dart';

/// Notification native de suivi du téléchargement hors-ligne (barre de progression),
/// active même lorsque l'utilisateur change d'écran ou retourne à l'accueil.
abstract final class DownloadNotificationService {
  static const MethodChannel _channel =
      MethodChannel('dev.cime.cime/download_notification');

  static Future<void> showProgress({
    required String title,
    required String subtitle,
    required int progress,
    bool indeterminate = false,
  }) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<bool>(
        'showProgress',
        <String, Object>{
          'title': title,
          'subtitle': subtitle,
          'progress': progress.clamp(0, 100),
          'indeterminate': indeterminate,
        },
      );
    } catch (_) {
      // Notification optionnelle : ne bloque jamais le téléchargement.
    }
  }

  static Future<void> showComplete({
    required String title,
    required String subtitle,
  }) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<bool>(
        'showComplete',
        <String, Object>{
          'title': title,
          'subtitle': subtitle,
        },
      );
    } catch (_) {
      // Notification optionnelle.
    }
  }

  static Future<void> cancel() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('cancel');
    } catch (_) {
      // Notification optionnelle.
    }
  }
}
