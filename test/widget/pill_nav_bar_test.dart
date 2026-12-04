import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/navigation_controller.dart';
import 'package:cime/widgets/pill_nav_bar.dart';

void main() {
  testWidgets(
    'PillNavBar affiche uniquement le nom de l’onglet actif et anime le changement',
    (WidgetTester tester) async {
      var selected = AppTab.map;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return PillNavBar(
                  currentTab: selected,
                  onSelect: (tab) => setState(() => selected = tab),
                );
              },
            ),
          ),
        ),
      );

      // Premier onglet par défaut : Carte
      expect(find.text('Carte'), findsOneWidget);
      expect(find.text('Traces'), findsNothing);
      expect(find.text('Offline'), findsNothing);
      expect(find.text('Réglages'), findsNothing);

      // Bascule sur Traces
      await tester.tap(find.byIcon(Icons.route_rounded));
      await tester.pumpAndSettle();

      expect(find.text('Traces'), findsOneWidget);
      expect(find.text('Carte'), findsNothing);
    },
  );
}
