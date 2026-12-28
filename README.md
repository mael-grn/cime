# Cime

Application mobile Flutter de cartographie montagne, ski de randonnée et hors-piste conçue **100 % hors-ligne** (*offline-first*).

## Fonctionnalités principales

- **Cartographie IGN Géoplateforme** : Plan IGN v2, imagerie satellite (Orthophotos), heatmap des pentes (30°–45°) avec opacité réglable et traces de randonnée hivernale.
- **Mode hors-ligne** : pré-téléchargement de zones en cache local SQLite, consultation des cartes, positionnement GPS et carnet accessibles sans réseau.
- **Suivi GPS & Carnet GPX** : enregistrement de traces (y compris en arrière-plan), profil altimétrique, épingles, dossiers et import/export au format standard GPX.
- **Aide à l'analyse neige & risque** : consultation des bulletins BERA, boussole à puff et évaluation terrain.

## Développement & Build

### Prérequis
- Flutter SDK (`^3.10.0`)
- Android SDK (pour les builds Android)

### Lancer en développement
```bash
flutter pub get
flutter run
```
*(Les appels Météo-France passent par le proxy Cloudflare Worker dans `workers/meteofrance-proxy/`, sans aucune clé API embarquée dans l'application. Pour utiliser un proxy personnel : `--dart-define=METEOFRANCE_PROXY_URL=https://...`.)*

### Build APK release signé (`arm64-v8a`)
Configurez `android/key.properties` avec votre keystore release (ignoré par Git), puis lancez :
```bash
flutter build apk --release --target-platform android-arm64
```

### Analyse & tests
```bash
flutter analyze
flutter test
```

## Sources & Attributions

- Données cartographiques : **© IGN - Géoplateforme** (Licence Ouverte / Etalab 2.0).

## Avertissement sécurité

Les cartes de pentes, traces hivernales et outils d'analyse neige sont uniquement des aides à la décision et ne constituent jamais une garantie de sécurité. Consultez systématiquement le **BERA**, équipez-vous du matériel de sécurité adapté (**DVA, pelle, sonde**) et évaluez les conditions réelles sur le terrain.

## Licence

Ce projet est distribué sous la **Mozilla Public License 2.0 (MPL-2.0)**.  
Voir le fichier [LICENSE](LICENSE) pour le texte complet de la licence.
