// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/views/tracks/library_all_content_page.dart';

/// Vue principale « Bibliothèque » :
/// - Grille 2×2 d'éléments épinglés (max 4, sans titre, masquée si vide)
/// - Liste complète des éléments directement en dessous (sans doublon des épinglés).
final class TracksView extends StatelessWidget {
  const TracksView({super.key});

  @override
  Widget build(BuildContext context) {
    return const LibraryAllContentPage(embedded: true);
  }
}
