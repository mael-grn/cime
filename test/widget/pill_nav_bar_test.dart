import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/navigation_controller.dart';
import 'package:cime/dialogs/cime_bottom_sheet.dart';
import 'package:cime/dialogs/tracks_add_dialog.dart';
import 'package:cime/widgets/pill_nav_bar.dart';

void main() {
  testWidgets(
    'PillNavBar affiche uniquement le nom de l’onglet actif et permet de revenir sur un ancien onglet',
    (WidgetTester tester) async {
      final nav = NavigationController();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListenableBuilder(
              listenable: nav,
              builder: (context, _) {
                return Stack(
                  children: <Widget>[
                    for (final tab in AppTab.values)
                      IgnorePointer(
                        ignoring: nav.currentTab != tab,
                        child: AnimatedOpacity(
                          opacity: nav.currentTab == tab ? 1.0 : 0.0,
                          duration: const Duration(milliseconds: 200),
                          child: Center(child: Text('page_${tab.name}')),
                        ),
                      ),
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: PillNavBar(
                        currentTab: nav.currentTab,
                        onSelect: nav.selectTab,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );

      // Départ sur Carte
      expect(find.text('Carte'), findsOneWidget);
      expect(find.text('Traces'), findsNothing);

      // Carte -> Traces -> Réglages -> retour Carte
      await tester.tap(find.byIcon(Icons.route_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Traces'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.tune_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Réglages'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.map_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Carte'), findsOneWidget);

      // Vérifie que les autres pages sont bien revenues à opacity 0.0
      final opacities = tester
          .widgetList<AnimatedOpacity>(find.byType(AnimatedOpacity))
          .take(3)
          .map((w) => w.opacity)
          .toList();
      expect(opacities, <double>[1.0, 0.0, 0.0]);

      nav.dispose();
    },
  );

  testWidgets(
    'PillNavBar affiche le bouton rond à droite et recentre la barre quand il disparaît',
    (WidgetTester tester) async {
      final nav = NavigationController();
      var actionTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListenableBuilder(
              listenable: nav,
              builder: (context, _) {
                final showTrailing = nav.currentTab == AppTab.map;
                return Align(
                  alignment: Alignment.bottomCenter,
                  child: PillNavBar(
                    currentTab: nav.currentTab,
                    onSelect: nav.selectTab,
                    trailingAction: showTrailing
                        ? PillNavAction(
                            icon: Icons.layers_rounded,
                            onTap: () => actionTapped = true,
                          )
                        : null,
                  ),
                );
              },
            ),
          ),
        ),
      );

      // Bouton rond visible sur Carte, ancré en bas d'écran (et non centré verticalement)
      final layersIcon = find.byIcon(Icons.layers_rounded);
      expect(layersIcon, findsOneWidget);
      final screenSize = tester.getSize(find.byType(Scaffold));
      final navBarRect = tester.getRect(find.byType(PillNavBar));
      expect(navBarRect.bottom, closeTo(screenSize.height, 1.0));
      expect(navBarRect.height, lessThan(100.0));
      final mapIconXWithAction =
          tester.getCenter(find.byIcon(Icons.map_rounded)).dx;

      await tester.tap(layersIcon);
      await tester.pump();
      expect(actionTapped, isTrue);

      // Passage sur Traces : le bouton rond disparaît et la barre se recentre vers la droite
      await tester.tap(find.byIcon(Icons.route_rounded));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.layers_rounded), findsNothing);
      final mapIconXWithoutAction =
          tester.getCenter(find.byIcon(Icons.map_rounded)).dx;
      expect(mapIconXWithoutAction, greaterThan(mapIconXWithAction));

      nav.dispose();
    },
  );

  testWidgets(
    'TracksAddDialog s’ouvre en morphisme via CimeBottomSheet et retourne l’action choisie',
    (WidgetTester tester) async {
      final buttonKey = GlobalKey();
      TracksAddAction? selectedAction;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return Align(
                  alignment: Alignment.bottomCenter,
                  child: PillNavBar(
                    currentTab: AppTab.tracks,
                    onSelect: (_) {},
                    trailingAction: PillNavAction(
                      icon: Icons.add_rounded,
                      buttonKey: buttonKey,
                      onTap: () async {
                        selectedAction = await TracksAddDialog.show(
                          context,
                          morphFromRect: CimeBottomSheet.rectFromKey(buttonKey),
                        );
                      },
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );

      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 180));
      await tester.pumpAndSettle();

      expect(find.text('Lancer une activité'), findsOneWidget);
      expect(find.text('Ajouter un point'), findsOneWidget);
      expect(find.text('Importer un GPX'), findsOneWidget);

      await tester.tap(find.text('Lancer une activité'));
      await tester.pumpAndSettle();
      expect(selectedAction, TracksAddAction.startActivity);
    },
  );
}
