// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter/widgets.dart';
import 'package:cime/enums/tutorial_avatar.dart';

/// Étape immuable d'un tutoriel contextuel :
/// - [avatar] : illustration affichée au-dessus du texte
/// - [title] : titre facultatif affiché au-dessus de l'explication
/// - [text] : texte explicatif pouvant contenir des jetons `{clé}` remplacés
///   par les icônes définies dans [icons]
/// - [onEnter] : action optionnelle déclenchée à l'arrivée sur cette étape
///   (ex. changement d'onglet / de page).
@immutable
final class TutorialStep {
  const TutorialStep({
    required this.avatar,
    required this.text,
    this.title,
    this.icons = const <String, IconData>{},
    this.onEnter,
  });

  final TutorialAvatar avatar;
  final String? title;
  final String text;
  final Map<String, IconData> icons;
  final VoidCallback? onEnter;
}
