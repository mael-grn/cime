import 'package:flutter_test/flutter_test.dart';
import 'package:cime/main.dart';

void main() {
  testWidgets('HomeView affiche les 4 actions Bento et les itinéraires', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const CimeApp());
    await tester.pumpAndSettle();

    expect(find.text('CARTE'), findsOneWidget);
    expect(find.text('PENTES'), findsOneWidget);
    expect(find.text('TRACES'), findsOneWidget);
    expect(find.text('OFFLINE'), findsOneWidget);
    expect(find.text('Itinéraires'), findsOneWidget);
    expect(find.text('Col des Crochues'), findsOneWidget);
  });
}
