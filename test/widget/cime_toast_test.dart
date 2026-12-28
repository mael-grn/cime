// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/widgets/generic/cime_toast.dart';

void main() {
  testWidgets('CimeToast s’affiche en pilule et disparaît automatiquement',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () {
                  CimeToast.show(
                    context,
                    'Cache vidé',
                    duration: const Duration(milliseconds: 500),
                  );
                },
                child: const Text('Afficher'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Afficher'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));

    expect(find.text('Cache vidé'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Cache vidé'), findsNothing);
  });

  testWidgets('CimeToast déclenche son action optionnelle et se ferme',
      (tester) async {
    var actionTriggered = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () {
                  CimeToast.show(
                    context,
                    'Permission requise',
                    actionLabel: 'RÉGLAGES',
                    onAction: () => actionTriggered = true,
                  );
                },
                child: const Text('Afficher'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Afficher'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));

    expect(find.text('RÉGLAGES'), findsOneWidget);
    await tester.tap(find.text('RÉGLAGES'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(actionTriggered, isTrue);
    expect(find.text('Permission requise'), findsNothing);
  });
}
