# DESIGN.md — Directives UI/UX pour Agent Flutter

> **RÈGLE D'OR POUR L'AGENT :** Ce design repose sur un **minimalisme radical**. L'interface doit respirer. Chaque pixel ajouté doit être justifié. **Interdiction formelle de surcharger l'écran** avec des éléments décoratifs inutiles.

---

## 1. Contraintes Anti-Surcharge (Strictes)

Les modèles de langage ont tendance à trop en faire. Tu dois impérativement respecter ces règles :
* **Zéro bruit visuel :** Pas de sous-titres explicatifs sous les titres de section. Pas de badges, tags, chips ou labels "Nouveau", "Actif", "Vérifié" sauf si explicitement demandé.
* **Pas d'ombres portées (`BoxShadow` / `elevation`) :** L'interface est 100 % **Flat**. La hiérarchie se fait uniquement par le contraste des couleurs et l'effet *frosted glass*, jamais par des ombres.
* **Pas de bordures inutiles :** N'ajoute pas de contours (`Border.all`) autour des cartes ou des conteneurs, sauf pour les boutons secondaires fantômes ou les champs de recherche subtils.
* **Texte ultra-concis :** Les labels d'action font 1 à 2 mots maximum (ex: `"ADD"`, `"SEND"`, `"CONVERT"`). Pas de phrases complètes dans les cartes.
* **Espace négatif :** Privilégie des marges généreuses (`20px` à `24px` sur les bords de l'écran) et des espacements aérés entre les blocs.
* **Jamais de texte coloré :** Tout texte doit rester neutre (noir, blanc ou gris selon le thème clair/sombre). Interdiction formelle d'utiliser du texte coloré, sauf demande explicite de l'utilisateur.

---

## 2. Palette de Couleurs (Extraite de la référence)

L'identité visuelle repose sur un contraste fort entre un fond sombre profond, des dégradés bleus atmosphériques givrés et des surfaces blanches pures.

### Couleurs de Base & Surfaces
* **Obsidian Black (Fond principal haut / Dark) :** `Color(0xFF070B12)`
* **Pure White (Fond principal bas / Light & Boutons primaires) :** `Color(0xFFFFFFFF)`
* **Surface Frosted Light (Cartes translucides sur dégradé) :** `Color(0xCCFFFFFF)` (Blanc à 80% d'opacité)
* **Surface Dark Translucent (Barre de recherche sur fond noir) :** `Color(0x1FFFFFFF)` (Blanc à 12% d'opacité)
* **Icône Container Light (Fond des icônes de liste) :** `Color(0xFFF3F5F8)`

### Palette des Bleus (Pour les dégradés Frosted)
* **Deep Midnight Blue :** `Color(0xFF0C1E3E)`
* **Electric Cobalt :** `Color(0xFF1D4E9E)`
* **Glacier Blue :** `Color(0xFF6B9AC4)`
* **Ice Mist Blue (Haut de l'écran d'accueil) :** `Color(0xFFD6E6F2)`

### Typographie & Sémantique
* **Texte sur fond clair :** `Color(0xFF0A0D14)` (Noir encre)
* **Texte secondaire / Sous-label :** `Color(0xFF7A828F)` (Gris neutre)
* **Texte sur fond sombre :** `Color(0xFFFFFFFF)`
* **Positif / Gain (ex: conversion) :** `Color(0xFF16A34A)`

---

## 3. L'Effet "Frosted Mesh Gradient" (Signature visuelle)

Pour reproduire l'arrière-plan moderne et texturé de la référence :
1. **Dégradé fluide :** Utilise un `LinearGradient` vertical ou diagonal allant du `0xFF070B12` (haut) vers `0xFF1D4E9E` (milieu) puis `0xFFD6E6F2` (bas), avec des transitions très douces (`stops: [0.0, 0.45, 0.85, 1.0]`).
2. **Effet Verre Dépoli (Frosted Glass) :** Sur les cartes flottantes au-dessus du dégradé (comme les 4 boutons d'action rapide), utilise `ClipRRect` + `BackdropFilter(filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16))` avec une couleur de fond `Color(0xD9FFFFFF)`.
3. **Grain subtil (Optionnel) :** Si possible, applique une très légère texture de bruit (*noise overlay* à 3-5% d'opacité) par-dessus le dégradé pour obtenir cet aspect "papier givré" haut de gamme.

---

## 4. Typographie & Hiérarchie

Utilise une police sans-serif géométrique et moderne (ex: `Plus Jakarta Sans`, `Inter`, ou `SF Pro Display`).

* **Chiffres Clés / Solde Hero :** `36sp` à `42sp`, `FontWeight.w500` (Medium, pas trop gras), `letterSpacing: -1.0`.
* **Titre d'écran (Onboarding) :** `28sp`, `FontWeight.w600`, `height: 1.15`, `letterSpacing: -0.5`.
* **Titre de section (ex: "Transactions") :** `18sp`, `FontWeight.w600`, couleur `0xFF0A0D14`.
* **Titre d'item de liste :** `15sp`, `FontWeight.w500`, couleur `0xFF0A0D14`.
* **Sous-titre d'item (1 ligne max) :** `13sp`, `FontWeight.w400`, couleur `0xFF7A828F`.
* **Micro-labels d'action (ex: "ADD") :** `11sp`, `FontWeight.w600`, en majuscules (`UPPERCASE`), `letterSpacing: 0.5`.

---

## 5. Composants Clés (Spécifications Flutter)

### A. Boutons Principaux (Full Rounded / Pill)
* **Forme :** `StadiumBorder()` ou `BorderRadius.circular(999)` (100 % arrondi sur les côtés).
* **Hauteur :** `54px` à `56px`.
* **Style :** Fond `0xFFFFFFFF`, texte `0xFF0A0D14` (`15sp`, `w600`), `elevation: 0`.
* **Bouton Secondaire (Texte seul) :** Pas de fond, pas de bordure, texte `0xFFFFFFFF` (`14sp`, `w500`).

### B. Grille d'Actions Rapides (Bento Cards)
* **Disposition :** 4 cartes alignées horizontalement (`Row` avec `Expanded` et `SizedBox(width: 10)`).
* **Forme :** `BorderRadius.circular(18)`.
* **Hauteur :** `96px` à `105px`.
* **Contenu interne (Strict) :** Aligné à gauche (`CrossAxisAlignment.start`), `padding: EdgeInsets.all(14)`.
  * En haut à gauche : Un petit carré noir (`28x28px`, `BorderRadius.circular(8)`, fond `0xFF0A0D14`) contenant une icône blanche (`16px`).
  * Un `Spacer()`.
  * En bas à gauche : Le label en 1 mot majuscule (`"ADD"`, `"SEND"`, etc.).

### C. Bottom Sheet / Liste Blanche (Transactions)
* **Conteneur :** Un bloc blanc pur (`0xFFFFFFFF`) remontant depuis le bas de l'écran avec des coins supérieurs très arrondis (`BorderRadius.vertical(top: Radius.circular(28))`).
* **En-tête de section :** Uniquement le titre à gauche (`Transactions`) et un lien discret à droite (`View all` en gris `0xFF7A828F`). **Aucun filtre, aucune barre de recherche ici.**
* **Items de liste (`ListTile` personnalisé) :**
  * **Leading :** Carré `44x44px`, `BorderRadius.circular(12)`, fond `0xFFF3F5F8` (ou avatar photo arrondi `12px`).
  * **Center :** Titre (1 ligne) + Sous-titre catégorie (1 ligne).
  * **Trailing :** Montant principal aligné à droite (`15sp`, `w600`). Optionnel : sous-montant en vert (`0xFF16A34A`) uniquement s'il y a conversion.
  * **Séparateurs :** **Aucun `Divider`**. Utilise uniquement un espacement vertical (`16px`) entre les lignes.

### D. Barre de Recherche (Header Dark)
* **Forme :** `BorderRadius.circular(999)` (Full rounded).
* **Hauteur :** `40px`.
* **Fond :** `Color(0x1FFFFFFF)` (Translucide sur le fond noir).
* **Contenu :** Icône loupe grise (`18px`) + texte `"Search"` (`14sp`, `0xFF7A828F`).

---

## 6. Exemple de Structure de Code Attendue

```dart
// Exemple d'implémentation d'un bouton d'action rapide conforme
Widget buildQuickAction({required IconData icon, required String label, required VoidCallback onTap}) {
  return Expanded(
    child: GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            height: 100,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xD9FFFFFF),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A0D14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, color: Colors.white, size: 16),
                ),
                const Spacer(),
                Text(
                  label.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF0A0D14),
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
```