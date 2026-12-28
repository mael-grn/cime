// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/settings_controller.dart';
import 'package:cime/dialogs/bug_report_dialog.dart';

void main() {
  testWidgets(
      'BugReportDialog désactive secouer pour signaler instantanément au clic',
      (tester) async {
    final settings = SettingsController();
    expect(settings.shakeToReportEnabled, isTrue);

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () {
                  BugReportDialog.show(
                    context,
                    settingsController: settings,
                  );
                },
                child: const Text('Ouvrir'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Ouvrir'));
    await tester.pumpAndSettle();

    expect(find.text('Signaler un bug'), findsOneWidget);
    expect(find.text('Désactiver « Secouer pour signaler »'), findsOneWidget);
    expect(find.byIcon(Icons.check_rounded), findsNothing);

    // Cocher la case désactive instantanément sans fermer la popup.
    await tester.tap(find.text('Désactiver « Secouer pour signaler »'));
    await tester.pumpAndSettle();

    expect(settings.shakeToReportEnabled, isFalse);
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);

    // Décocher réactive instantanément.
    await tester.tap(find.text('Désactiver « Secouer pour signaler »'));
    await tester.pumpAndSettle();

    expect(settings.shakeToReportEnabled, isTrue);
    expect(find.byIcon(Icons.check_rounded), findsNothing);

    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(find.text('Signaler un bug'), findsNothing);

    settings.dispose();
  });
}
