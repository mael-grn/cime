// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter_compass/flutter_compass.dart';

/// Service boussole filtré (ignore les micro-oscillations < 1.5° pour la batterie).
final class CompassService {
  const CompassService();

  Stream<double> headingStream({double minDeltaDegrees = 1.5}) {
    final events = FlutterCompass.events;
    if (events == null) {
      return const Stream<double>.empty();
    }

    double? lastHeading;
    return events
        .map((event) => event.heading)
        .where((heading) => heading != null)
        .cast<double>()
        .where((heading) {
          final prev = lastHeading;
          if (prev == null) {
            lastHeading = heading;
            return true;
          }
          final diff = ((heading - prev + 540.0) % 360.0) - 180.0;
          if (diff.abs() < minDeltaDegrees) return false;
          lastHeading = heading;
          return true;
        });
  }
}
