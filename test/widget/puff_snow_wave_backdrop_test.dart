// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/enums/snow_quality.dart';
import 'package:cime/widgets/specific/snow/puff_snow_wave_backdrop.dart';

void main() {
  testWidgets('PuffSnowWaveBackdrop renders across directional & size states',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: PuffSnowWaveBackdrop(
            quality: SnowQuality.powder,
            hasChange: true,
            isLoading: false,
            zoneSize: 0.75,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(PuffSnowWaveBackdrop), findsOneWidget);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: PuffSnowWaveBackdrop(
            quality: SnowQuality.springCorn,
            hasChange: false,
            isLoading: false,
            zoneSize: 0.35,
            guideRelativeAngleRad: 1.2,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(PuffSnowWaveBackdrop), findsOneWidget);
  });
}
