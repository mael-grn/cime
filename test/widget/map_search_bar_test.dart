// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/models/search_place.dart';
import 'package:cime/widgets/generic/cime_loader.dart';
import 'package:cime/widgets/specific/map/map_search_bar.dart';
import 'package:cime/widgets/specific/map/map_search_parts.dart';

void main() {
  testWidgets('MapSearchActionButton transforms into CimeLoader when loading',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: MapSearchActionButton(
            size: 48,
            backgroundColor: Color(0xFF1C5A8A),
            iconColor: Colors.white,
            isLoading: false,
          ),
        ),
      ),
    );
    expect(find.byType(CimeLoader), findsNothing);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: MapSearchActionButton(
            size: 48,
            backgroundColor: Color(0xFF1C5A8A),
            iconColor: Colors.white,
            isLoading: true,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byType(CimeLoader), findsOneWidget);
  });

  testWidgets('Opening MapSearchBar shows no default placeholder panel',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topRight,
            child: MapSearchBar(
              localTracks: const [],
              isActive: false,
              onActiveChanged: (_) {},
              onPlaceSelected: (_) {},
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byType(MapSearchBar));
    await tester.pump(const Duration(milliseconds: 500));

    expect(
      find.textContaining('Tapez pour rechercher'),
      findsNothing,
    );
    expect(find.byKey(const ValueKey<String>('search_results_panel')), findsNothing);
    expect(find.byKey(const ValueKey<String>('search_bar_input')), findsOneWidget);
  });

  testWidgets('MapSearchResultRow toggles bookmark on repeated taps',
      (tester) async {
    var saved = false;
    var toggleCount = 0;
    const place = SearchPlace(
      name: 'Mont Blanc',
      subtitle: 'Sommet',
      lat: 45.8326,
      lng: 6.8652,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return MapSearchResultRow(
                place: place,
                isSaved: saved,
                onTap: () {},
                onToggleSave: () {
                  toggleCount++;
                  setState(() => saved = !saved);
                },
              );
            },
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.bookmark_border_rounded), findsOneWidget);
    await tester.tap(find.byIcon(Icons.bookmark_border_rounded));
    await tester.pumpAndSettle();
    expect(saved, isTrue);
    expect(toggleCount, 1);
    expect(find.byIcon(Icons.bookmark_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.bookmark_rounded));
    await tester.pumpAndSettle();
    expect(saved, isFalse);
    expect(toggleCount, 2);
    expect(find.byIcon(Icons.bookmark_border_rounded), findsOneWidget);
  });
}
