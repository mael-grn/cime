// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/navigation_controller.dart';
import 'package:cime/enums/tutorial_avatar.dart';
import 'package:cime/models/tutorial_step.dart';

/// Définitions centralisées des tutoriels contextuels de Cime.
abstract final class AppTutorials {
  static const String welcomeId = 'welcome_onboarding';
  static const String puffCompassId = 'puff_compass';

  /// Tutoriel de la boussole à neige (une seule étape).
  static const List<TutorialStep> puffCompassSteps = <TutorialStep>[
    TutorialStep(
      avatar: TutorialAvatar.explaining,
      text: 'Pointe ton téléphone dans différentes directions pour voir '
          'la qualité de la neige face à toi.',
    ),
  ];

  /// Tutoriel de premier lancement (Carte → Bibliothèque → retour Carte).
  static List<TutorialStep> welcomeSteps(NavigationController nav) {
    return <TutorialStep>[
      TutorialStep(
        avatar: TutorialAvatar.thumbsUp,
        text: 'Bienvenue sur Cime ! Voici ta page d’accueil. Explore la carte, '
            'recherche un lieu ou touche un point pour analyser la neige et '
            'les risques. Appuie sur {layers} pour changer de fond de carte '
            'et activer les filtres d’affichage (pentes, neige, pistes…).',
        icons: const <String, IconData>{'layers': Icons.layers_rounded},
        onEnter: () => nav.selectTab(AppTab.map),
      ),
      TutorialStep(
        avatar: TutorialAvatar.explaining,
        text: 'Ici dans ta bibliothèque, tu peux stocker tes sorties '
            'enregistrées, importer des traces GPX, sauvegarder des points, '
            'tout organiser en dossiers et préparer tes sorties hors-ligne.',
        onEnter: () => nav.selectTab(AppTab.tracks),
      ),
      TutorialStep(
        avatar: TutorialAvatar.thumbsUp,
        text: 'Je te laisse découvrir ! Je reviendrai t’expliquer les autres '
            'fonctionnalités au fur et à mesure de ta découverte.',
        onEnter: () => nav.selectTab(AppTab.map),
      ),
    ];
  }
}
