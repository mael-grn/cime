import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/navigation_controller.dart';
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

      // Carte -> Traces -> Offline -> retour Carte
      await tester.tap(find.byIcon(Icons.route_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Traces'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.cloud_off_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Offline'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.map_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Carte'), findsOneWidget);

      // Vérifie que la page Offline est bien revenue à opacity 0.0
      final opacities = tester
          .widgetList<AnimatedOpacity>(find.byType(AnimatedOpacity))
          .take(4)
          .map((w) => w.opacity)
          .toList();
      expect(opacities, <double>[1.0, 0.0, 0.0, 0.0]);

      nav.dispose();
    },
  );
}
