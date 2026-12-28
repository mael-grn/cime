// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter/services.dart';
import 'package:cime/core/theme/app_color_palettes.dart';

/// Récupère la palette dynamique système Material You (Android 12+)
/// sans aucune dépendance réseau ni plugin tiers.
final class DynamicColorService {
  const DynamicColorService();

  static const MethodChannel _channel =
      MethodChannel('dev.cime.cime/dynamic_color');

  /// Retourne la palette Material You active du système, ou `null` si la
  /// plateforme ne la supporte pas (Android < 12, tests unitaires, etc.).
  Future<AppPaletteSpec?> loadSystemPalette() async {
    try {
      final tones = await _channel.invokeListMethod<int>('getAccentTones');
      if (tones == null || tones.length < 8) return null;
      return AppPaletteSpec.fromAndroidAccentTones(tones);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}
