// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter/services.dart';

/// Passerelle native pour l'ouverture du formulaire de rapport de bug GitHub
/// et la détection du geste « secouer le téléphone ».
final class BugReportService {
  BugReportService._();

  static final BugReportService instance = BugReportService._();

  static const String newIssueUrl =
      'https://github.com/mael-grn/cime/issues/new';

  static const MethodChannel _channel =
      MethodChannel('dev.cime.cime/bug_report');

  VoidCallback? _onShakeDetected;
  bool _handlerBound = false;

  void setOnShakeDetectedHandler(VoidCallback? handler) {
    _onShakeDetected = handler;
    if (!_handlerBound) {
      _handlerBound = true;
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'onShakeDetected') {
          _onShakeDetected?.call();
        }
      });
    }
  }

  Future<void> setShakeDetectionEnabled(bool enabled) async {
    try {
      await _channel.invokeMethod<bool>(
        'setShakeDetectionEnabled',
        <String, Object>{'enabled': enabled},
      );
    } catch (_) {
      // Plateforme sans canal natif (ex. tests unitaires / desktop).
    }
  }

  Future<bool> openBugReportPage() async {
    try {
      final opened = await _channel.invokeMethod<bool>(
        'openUrl',
        <String, Object>{'url': newIssueUrl},
      );
      return opened == true;
    } catch (_) {
      return false;
    }
  }
}
