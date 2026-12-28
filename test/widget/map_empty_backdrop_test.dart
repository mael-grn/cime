// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/widgets/specific/map/map_empty_backdrop.dart';

void main() {
  testWidgets('MapEmptyBackdrop renders cleanly in light and dark themes',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        themeMode: ThemeMode.light,
        home: Scaffold(
          body: MapEmptyBackdrop(),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(MapEmptyBackdrop), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: const Scaffold(
          body: MapEmptyBackdrop(),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(MapEmptyBackdrop), findsOneWidget);
  });
}
