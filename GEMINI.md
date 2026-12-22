Voici ton `GEMINI.md` adapté pour ton application mobile Flutter de cartographie montagne / ski de rando (pense bien à le dupliquer à l'identique dans `CLAUDE.md` selon la règle 0).

```markdown
# Directives d'Architecture, de Développement et de Bonnes Pratiques — Projet Flutter (Cartographie Montagne & Ski de Rando)

Ce fichier définit les règles strictes que l'agent IA doit impérativement suivre lors de toute génération, modification ou refactorisation de code dans ce dépôt. **Aucune exception à ces règles n'est tolérée sans validation explicite de l'utilisateur.**

---

## 0. Méta-Règle : Synchronisation des Fichiers de Consignes
- **Synchronisation obligatoire** : Ce projet utilise à la fois `GEMINI.md` et `CLAUDE.md`.
- Toute modification, ajout ou suppression d'une règle dans `GEMINI.md` **doit immédiatement et systématiquement être répercutée à l'identique dans `CLAUDE.md`** (et inversement).
- Les deux fichiers doivent être strictement synchronisés en permanence.

---

## 1. Philosophie Générale & Qualité du Code
- **Séparation stricte des responsabilités (SoC - Separation of Concerns)** : Chaque classe, fonction ou widget ne doit avoir qu'une seule et unique raison de changer (Single Responsibility Principle). La logique cartographique, le parsing GPX, le stockage des tuiles et l'UI doivent rester strictement découplés.
- **Limitation de la taille des fichiers** :
  - Limiter au maximum le nombre de lignes par fichier (idéalement **< 150-200 lignes**).
  - Dès qu'un fichier commence à grossir (notamment les écrans carte et les contrôleurs), le découper immédiatement en sous-composants, classes auxiliaires ou fichiers séparés.
- **Principes SOLID, DRY & KISS** :
  - Ne jamais dupliquer de code (DRY).
  - Garder des implémentations lisibles, typées et prévisibles.
- **Typage fort & Null Safety** :
  - Exploiter pleinement le Sound Null Safety de Dart.
  - **Interdiction d'utiliser `dynamic`** (sauf lors du décodage JSON/XML brut au niveau de la sérialisation des `models`, qui doit être immédiatement converti en objet typé).
  - Éviter l'opérateur d'assertion non-null (`!`) ; privilégier le pattern matching, les gardes de type ou les valeurs par défaut (`??`).
- **Performance Flutter & Fluidité Cartographique** :
  - Utiliser `const` partout où c'est possible (constructeurs, widgets, décorations, paddings).
  - Ne jamais exécuter d'opérations coûteuses (parsing GPX lourd, calcul de dénivelé, écriture de tuiles) dans la méthode `build()` ni sur le thread principal UI : déporter les traitements lourds dans des `Isolate` (`compute`).

---

## 2. Architecture et Structure des Dossiers

Le code source dans `lib/` et les tests dans `test/` doivent respecter scrupuleusement l'arborescence suivante :

```text
├── lib/
│   ├── core/
│   │   ├── config/        # Constantes IGN Géoplateforme (URLs WMTS/WFS, identifiants de couches, attributions)
│   │   ├── router/        # Configuration du routeur, routes nommées, guards
│   │   ├── theme/         # Couleurs (dont modes jour/nuit/neige), typographies, TextStyles, ThemeData, dimensions
│   │   └── provider/      # Client HTTP/tuiles centralisé, gestion offline/timeouts, base locale (SQLite/MBTiles)
│   ├── models/            # Entités immuables (Track, Waypoint, MapLayerConfig, OfflineRegion, ElevationPoint)
│   ├── services/          # Accès aux flux IGN, cache hors-ligne des tuiles, parseur/exporteur GPX, GPS & capteurs
│   ├── controllers/       # Logique métier, gestion d'état (carte, couches actives, opacité, enregistrement trace)
│   ├── views/             # Pages / Écrans (organisés par feature : map/, offline/, tracks/, settings/)
│   ├── widgets/           # Composants UI réutilisables (sélecteur de couches, barre d'altitude, boussole, échelle)
│   ├── dialogs/           # Boîtes de dialogue, modales et bottom sheets (import GPX, téléchargement zone, avertissement)
│   ├── enums/             # Énumérations globales typées (LayerType, SlopeThreshold, GpsAccuracyMode, etc.)
│   ├── exceptions/        # Classes d'exceptions personnalisées et typées (TileDownloadException, GpxParseException, etc.)
│   ├── utils/             # Fonctions utilitaires pures (calculs haversine, dénivelé cumulé, formatage coordonnées/pentes)
│   └── main.dart          # Point d'entrée minimaliste de l'application
└── test/                  # Miroir de l'architecture lib/ pour les tests
    ├── unit/              # Tests unitaires (calculs géo, parsing GPX, controllers, services, models)
    ├── widget/            # Tests de composants et de vues
    └── integration/       # Tests de flux complets (import GPX, gestion cache)
```

---

## 3. Cartographie, Flux IGN & Mode Hors-Ligne (Offline-First)
- **Approche 100 % Offline-First (Zone Blanche / Montagne)** :
  - L'affichage des cartes en cache, le positionnement GPS, l'enregistrement de trace et la consultation des waypoints doivent fonctionner **intégralement sans réseau**.
  - Aucune requête réseau bloquante ne doit empêcher le démarrage ou la fluidité de la carte sur le terrain.
- **Sources Cartographiques Officielles (IGN Géoplateforme - `data.geopf.fr`)** :
  - **Fond topographique (Plan IGN)** : `GEOGRAPHICALGRIDSYSTEMS.PLANIGNV2`
  - **Imagerie satellite (Orthophotos)** : `ORTHOIMAGERY.ORTHOPHOTOS`
  - **Heatmap des pentes (30°, 35°, 40°, 45°)** : `GEOGRAPHICALGRIDSYSTEMS.SLOPES.MOUNTAIN` (couche superposable avec opacité réglable)
  - **Traces de randonnée hivernale (ski de rando / raquettes)** : `TRACES.RANDO.HIVERNALE` (WMTS / WFS)
  - *Extensibilité* : L'architecture des couches doit rester modulaire pour pouvoir ajouter facilement d'autres sources libres (ex. OpenTopoMap, OpenSnowMap, courbes de niveau).
- **Respect des Licences & Attributions** :
  - Les données Open Data de l'IGN (Licence Ouverte / Etalab 2.0) imposent l'affichage visible de la mention d'attribution (ex. `© IGN - Géoplateforme`) sur l'écran carte et dans la section « À propos ».
  - Ne jamais intégrer de clés privées ou de flux soumis à redevance (ex. SCAN 25) sans configuration explicite de l'utilisateur et respect des droits associés.
- **Gestion du Cache de Tuiles & Stockage Local** :
  - Les tuiles doivent être stockées localement de façon performante (ex. SQLite / MBTiles) avec gestion de la taille maximale, affichage du poids occupé par zone et suppression propre.
  - Lors du pré-téléchargement de zones hors-ligne (emprise + plage de zooms), limiter strictement la concurrence des requêtes HTTP (rate limiting) pour ne pas saturer les serveurs de la Géoplateforme ni la batterie.
- **Interopérabilité GPX** :
  - L'application doit privilégier le format standard **GPX** (import/export de traces et waypoints) pour garantir la portabilité des données avec les outils externes (Iphigénie, Camptocamp, Skitour, montres GPS).

---

## 4. GPS, Capteurs, Batterie & Sécurité en Montagne
- **Optimisation Batterie & Arrière-Plan** :
  - Le suivi GPS et l'enregistrement de trace doivent limiter les réveils inutiles, permettre l'adaptation de la fréquence d'échantillonnage et rester fonctionnels écran éteint / en arrière-plan.
  - Éviter les reconstructions UI à chaque tick GPS si la position ou le cap n'ont pas changé de manière significative.
- **Lisibilité Terrain** :
  - L'interface sur la carte doit privilégier le contraste élevé, des zones tactiles larges (utilisables avec des gants ou par faible luminosité) et une gestion propre des gestes (rotation, verrouillage nord, centrage GPS).
- **Clause de Sécurité** :
  - Les cartes de pentes et traces hivernales sont des aides à la décision, jamais une garantie de sécurité. L'application doit inclure un avertissement explicite rappelant la nécessité de consulter le BERA, de disposer du matériel de sécurité adapté (DVA, pelle, sonde) et d'évaluer les conditions sur le terrain.

---

## 5. Règles UI Strictes
- **Jamais de texte coloré** : Tout texte doit rester neutre (noir/blanc/gris selon le thème clair/sombre). **Interdiction absolue d'utiliser du texte coloré**, sauf demande explicite de l'utilisateur.

---

## 6. Gestion Git & Commits Réguliers
- **Commits réguliers et atomiques** : Après chaque fonctionnalité complète, correction importante ou étape validée (`flutter analyze` / tests verts), l'agent doit proposer ou effectuer un **commit propre** avec un message clair et descriptif.
- Ne pas accumuler des dizaines de fichiers modifiés sans historique : découper les avancées en commits cohérents (sans jamais commiter de fichiers temporaires de labo ou de debug).
```
