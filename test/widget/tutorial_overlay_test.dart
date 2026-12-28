// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/navigation_controller.dart';
import 'package:cime/controllers/settings_controller.dart';
import 'package:cime/core/config/app_tutorials.dart';
import 'package:cime/dialogs/tutorial_overlay.dart';
import 'package:cime/enums/tutorial_avatar.dart';
import 'package:cime/models/tutorial_step.dart';

void main() {
  testWidgets('TutorialOverlay affiche Compris sur une étape unique et se ferme',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () {
                  TutorialOverlay.show(
                    context,
                    steps: const <TutorialStep>[
                      TutorialStep(
                        avatar: TutorialAvatar.explaining,
                        text: 'Explication unique de test.',
                      ),
                    ],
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
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('Explication unique de test.'), findsOneWidget);
    expect(find.text('Compris'), findsOneWidget);
    expect(find.text('Suivant'), findsNothing);

    await tester.tap(find.text('Compris'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Explication unique de test.'), findsNothing);
  });

  testWidgets('TutorialOverlay passe de Suivant à Compris en multi-étapes',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () {
                  TutorialOverlay.show(
                    context,
                    steps: const <TutorialStep>[
                      TutorialStep(
                        avatar: TutorialAvatar.thinking,
                        text: 'Première étape.',
                      ),
                      TutorialStep(
                        avatar: TutorialAvatar.thumbsUp,
                        text: 'Deuxième étape.',
                      ),
                    ],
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
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('Première étape.'), findsOneWidget);
    expect(find.text('Suivant'), findsOneWidget);

    await tester.tap(find.text('Suivant'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));

    expect(find.text('Deuxième étape.'), findsOneWidget);
    expect(find.text('Compris'), findsOneWidget);

    await tester.tap(find.text('Compris'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Deuxième étape.'), findsNothing);
  });

  test('SettingsController mémorise et réinitialise les tutoriels vus',
      () async {
    final settings = SettingsController();
    expect(settings.hasSeenTutorial('map_intro'), isFalse);

    settings.markTutorialSeen('map_intro');
    expect(settings.hasSeenTutorial('map_intro'), isTrue);

    await settings.resetTutorials();
    expect(settings.hasSeenTutorial('map_intro'), isFalse);
    expect(settings.seenTutorialIds, isEmpty);
  });

  testWidgets(
      'AppTutorials.welcomeSteps affiche titre, icône calques et change d’onglet',
      (tester) async {
    final nav = NavigationController();

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () {
                  TutorialOverlay.show(
                    context,
                    steps: AppTutorials.welcomeSteps(nav),
                  );
                },
                child: const Text('Lancer'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Lancer'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    // Étape 1 : Carte + titre + icône calques
    expect(nav.currentTab, AppTab.map);
    expect(find.text('Bienvenue sur Cime'), findsOneWidget);
    expect(find.byIcon(Icons.layers_rounded), findsOneWidget);
    expect(find.text('Suivant'), findsOneWidget);

    // Étape 2 : Bibliothèque sans titre
    await tester.tap(find.text('Suivant'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));

    expect(nav.currentTab, AppTab.tracks);
    expect(find.text('Bienvenue sur Cime'), findsNothing);
    expect(find.text('Suivant'), findsOneWidget);

    // Étape 3 : retour Carte + bouton Compris
    await tester.tap(find.text('Suivant'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));

    expect(nav.currentTab, AppTab.map);
    expect(find.text('Compris'), findsOneWidget);

    await tester.tap(find.text('Compris'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Compris'), findsNothing);
    nav.dispose();
  });
}
