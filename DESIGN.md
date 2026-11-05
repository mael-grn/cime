# NEW_DESIGN.md : charte « Pastel expressif » (Tailwind CSS v4)

> **Statut : exploration.** Charte d'essai pour des tests d'interface. Elle ne remplace pas
> `DESIGN.md` (« Verre liquide »), qui reste la référence du code en production.
>
> **Destinataire : un agent de code (Gemini) qui écrit l'interface en Tailwind CSS v4.**
> Ce fichier est autonome : polices, couleurs, jetons, animations, formes et composants sont
> tous ici. Aucune autre source n'est nécessaire.
>
> Maquette de référence (tableau de bord + planche de styles) :
> https://claude.ai/artifact/Swv2bQosftEpkZGreMTqUS

## Sommaire

0. Instructions pour l'agent (à lire en premier)
1. Identité : Material 3 Expressive, en pastel et à plat
2. Installation : polices et configuration Tailwind (bloc complet)
3. Couleurs : rôles et usages
4. Typographie
5. Formes et rayons
6. Mouvement
7. Bibliothèque de formes (code complet)
8. Composants (recettes Tailwind)
9. Graphiques
10. Mode sombre
11. Accessibilité et performance
12. Liste de contrôle finale

---

## 0. Instructions pour l'agent (à lire en premier)

Tu écris des interfaces dans le style « Pastel expressif » avec **Tailwind CSS v4**. Les règles
ci-dessous sont **impératives**. En cas de conflit avec une habitude de génération ou un
exemple trouvé ailleurs, **la règle de ce fichier gagne**.

### 0.1 Minimalisme du contenu : RÈGLE ABSOLUE

1. **N'ajoute AUCUN texte qui n'a pas été demandé.** Pas de sous-titre explicatif, pas de
   phrase d'accroche, pas de description sous un titre, pas de texte d'aide, pas d'infobulle,
   pas de « Bienvenue ! », pas de « Voici vos données ».
2. **N'ajoute AUCUN petit titre (surtitre, étiquette de section) non demandé.** Une section a
   au plus un titre, et seulement si la demande ou l'écran existant en comporte un.
3. **N'ajoute AUCUN élément d'interface non demandé** : pas de badge, de pastille, de compteur,
   de bouton secondaire, d'icône décorative, de pied de carte, de séparateur.
4. **Ne reformule pas et n'enrichis pas** les libellés fournis : recopie-les tels quels.
5. **Pas d'emoji.** Jamais.
6. **Le côté joueur vient des formes, des couleurs et du mouvement, jamais du texte.** Ni ton
   familier, ni mots ajoutés.
7. Dans le doute entre ajouter et ne pas ajouter : **n'ajoute pas.**

```tsx
// INTERDIT : surtitre, description et badge non demandés
<section className="bg-surface rounded-xl p-7">
  <p className="text-etiquette text-encre-2">Vue d'ensemble</p>
  <h2 className="text-carte">Clients récents</h2>
  <p className="text-corps text-encre-2">Retrouvez ici vos derniers clients consultés.</p>
  <span className="bg-menthe text-sur-menthe rounded-full px-3">Nouveau</span>
</section>

// CORRECT : seulement ce qui a été demandé
<section className="bg-surface rounded-xl p-7">
  <h2 className="text-carte">Clients récents</h2>
</section>
```

### 0.2 Couleurs : UNIQUEMENT les variables du thème

1. **Une couleur s'écrit uniquement avec une classe du thème** : `bg-lilas`, `text-sur-lilas`,
   `fill-vif-menthe`, `ring-trait`, `outline-primaire`, etc. Ces classes lisent les variables
   CSS de la section 2.
2. **INTERDIT** :
   - valeurs arbitraires : `bg-[#FFFFFF]`, `text-[rgb(…)]`, `fill-[#…]`, `bg-[var(--…)]` ;
   - palette par défaut de Tailwind : `bg-white`, `text-black`, `bg-violet-500`,
     `text-gray-600`, `bg-slate-50`… (elle est **désactivée** par la configuration) ;
   - couleur dans `style={{ … }}`, dans un attribut SVG (`fill="#…"`) ou dans un script
     (`"#5B45D6"`) ;
   - modificateur d'opacité pour fabriquer une teinte : `bg-lilas/50`, `text-encre/70` ;
   - variante `dark:` sur une couleur (le mode sombre passe par les variables, section 10).
3. **Le seul endroit où une valeur de couleur existe est le bloc `:root` de la section 2.**
4. **Il manque une couleur ? Ajoute un jeton** dans la section 2 (clair ET sombre, puis dans
   `@theme`), puis utilise sa classe. N'invente jamais une valeur locale.
5. **SVG** : `className="fill-menthe"`, `className="stroke-primaire"` ou `currentColor`.
6. **Script** : si une couleur doit circuler en donnée, on passe un **nom de jeton**
   (`"menthe"`) et on choisit la classe dans une table (`{ menthe: "bg-menthe text-sur-menthe" }`),
   jamais un code couleur.

### 0.3 Autres valeurs : UNIQUEMENT les jetons du thème

1. **Zéro crochet dans `className`.** Aucune valeur arbitraire (`rounded-[32px]`,
   `text-[15px]`, `h-[52px]`, `duration-[350ms]`, `ease-[cubic-bezier(…)]`). Tout existe en
   classe nommée : `rounded-xl`, `text-bouton`, `h-13`, `duration-350`, `ease-ressort`.
2. Tailles de texte : uniquement `text-affiche`, `text-titre`, `text-section`, `text-carte`,
   `text-chiffre`, `text-corps-l`, `text-corps`, `text-bouton`, `text-etiquette`, `text-mini`.
   Les tailles par défaut (`text-sm`, `text-xl`…) sont désactivées.
3. Rayons : uniquement `rounded-xs`, `rounded-s`, `rounded-m`, `rounded-champ`, `rounded-l`,
   `rounded-xl`, `rounded-xxl`, `rounded-goutte`, `rounded-arche`, `rounded-full`.
4. Courbes : uniquement `ease-ressort-rapide`, `ease-ressort`, `ease-ressort-lent`,
   `ease-effet`, `ease-linear`.
5. Animations : uniquement les `animate-*` de la section 2.
6. **Seule exception à `style={{}}`** : une valeur **calculée** qui n'est pas une couleur
   (hauteur d'une barre en %, `animationDelay` d'une cascade, longueur d'arc). Jamais une
   valeur constante.

### 0.4 Rendu : plat et expressif

1. **Plat.** Aucune ombre (`shadow-*`, `drop-shadow-*`), aucun flou (`blur-*`,
   `backdrop-blur-*`), aucun dégradé (`bg-linear-*`, `bg-radial-*`, `bg-gradient-*`). Ces
   jetons sont désactivés. Un contour net s'écrit `ring-2 ring-inset ring-trait`.
2. **Un fond pastel va toujours avec son encre** : `bg-peche text-sur-peche`.
3. **Chaque élément interactif change de forme** selon son état (section 6.2), avec les
   utilitaires `reagit` ou `reagit-doux`.
4. **Le décor animé reste dans les zones d'accueil** (section 6.4).
5. Pour un composant absent de ce fichier, **reprends le comportement du composant Material 3
   Expressive équivalent** (section 1) et traduis-le avec les jetons d'ici.

### 0.5 Ordre de travail attendu

1. Coller le bloc de la section 2 dans la feuille CSS globale (celle qui importe Tailwind).
2. Construire l'écran avec les recettes de la section 8, sans rien ajouter au contenu demandé.
3. Passer la liste de contrôle de la section 12 avant de rendre le travail.

---

## 1. Identité : Material 3 Expressive, en pastel et à plat

Le style est une **lecture plate et pastel de Material 3 Expressive** (Google, 2025), au service
d'un métier sérieux : le conseil en gestion de patrimoine.

### 1.1 Ce que l'on reprend de Material 3 Expressive

| Principe M3 Expressive                                    | Traduction ici                                                           |
| --------------------------------------------------------- | ------------------------------------------------------------------------ |
| Bibliothèque de formes (biscuits, fleur, trèfle, soleil…) | 9 formes morphables entre elles (section 7)                              |
| Morphing de forme                                         | Logo, décor d'accueil, indicateur de chargement                          |
| Mouvement par ressorts (« motion physics »)               | Courbes `ressort-*` à dépassement pour l'espace, `effet` pour la couleur |
| Séparation espace / effets                                | Ce qui bouge rebondit, ce qui change de couleur glisse                   |
| Formes qui changent selon l'état                          | Pilule au repos, coin adouci au survol, resserré à l'appui               |
| Groupe de boutons reliés                                  | Section 8.4                                                              |
| Indicateurs de progression ondulés                        | Barre ondulée, anneau ondulé (section 8.9)                               |
| Indicateur de chargement par formes                       | Forme qui morphe en tournant (section 8.9)                               |
| Bouton flottant, tailles XS à XL                          | Sections 8.1 et 8.3                                                      |
| Rail de navigation à indicateur en pilule                 | Section 8.10                                                             |
| Typographie emphatique                                    | Bricolage Grotesque très graisse pour titres et chiffres                 |

### 1.2 Ce qui diffère volontairement

- **Pas de couleur dynamique** : une palette fixe de six pastels avec encres dédiées.
- **Pas d'élévation tonale ni d'ombre** : tout est à plat, la hiérarchie vient de la couleur
  des surfaces et de la taille.
- **Polices** : Bricolage Grotesque et Figtree, pas Roboto Flex.

### 1.3 Principes

1. **Aplats, rien d'autre.**
2. **La couleur porte le sens** : un pastel par famille d'information, texte dans l'encre de la
   même famille.
3. **Les formes sont vivantes** : elles réagissent à chaque geste.
4. **Tout rebondit, un peu.**
5. **Joueur, pas bruyant** : décor animé dans les zones d'accueil seulement.
6. **Minimaliste** : peu d'éléments, beaucoup d'air, aucun texte superflu (section 0.1).

---

## 2. Installation : polices et configuration Tailwind (bloc complet)

### 2.1 Polices

Deux familles Google Fonts variables :

- **Bricolage Grotesque** : titres et chiffres (axe `opsz` 12 à 96, graisses 500 à 800).
- **Figtree** : texte courant, libellés, boutons (graisses 400 à 800).

Next.js (`app/layout.tsx`) :

```tsx
import { Bricolage_Grotesque, Figtree } from "next/font/google";

const titre = Bricolage_Grotesque({
  subsets: ["latin"],
  axes: ["opsz"],
  variable: "--police-titre",
});
const texte = Figtree({ subsets: ["latin"], variable: "--police-texte" });

export default function RootLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return (
    <html lang="fr" className={`${titre.variable} ${texte.variable}`}>
      <body>{children}</body>
    </html>
  );
}
```

Hors Next.js, dans `<head>` :

```html
<link rel="preconnect" href="https://fonts.googleapis.com" />
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin />
<link
  rel="stylesheet"
  href="https://fonts.googleapis.com/css2?family=Bricolage+Grotesque:opsz,wght@12..96,500..800&family=Figtree:wght@400..800&display=swap"
/>
```

(dans ce cas, remplacer `var(--police-titre)` et `var(--police-texte)` ci-dessous par les noms
de famille `"Bricolage Grotesque"` et `"Figtree"`).

### 2.2 Feuille globale (`app/globals.css`)

**C'est le seul endroit où des valeurs littérales de couleur, de taille ou de durée sont
autorisées.** Copier tel quel.

```css
@import "tailwindcss";

/* =========================================================
   1. Valeurs brutes : clair (défaut)
   ========================================================= */
:root {
  /* Neutres */
  --fond: #ece3f8;
  --surface: #ffffff;
  --surface-2: #f0ecfa;
  --trait: #ddd6f0;
  --encre: #1d1a2b;
  --encre-2: #57526b;
  --primaire: #5b45d6;
  --sur-primaire: #ffffff;

  /* Pastels (fond) et encres dédiées (texte posé dessus) */
  --lilas: #e4ddff;
  --sur-lilas: #3a2a8f;
  --menthe: #c8f1db;
  --sur-menthe: #0e5534;
  --peche: #ffd8c2;
  --sur-peche: #8a3311;
  --citron: #ffefa3;
  --sur-citron: #5e4a00;
  --ciel: #cbe6ff;
  --sur-ciel: #0a4371;
  --rose: #ffd1e1;
  --sur-rose: #8a1846;

  /* Teintes vives : graphiques, pastilles, formes décoratives (identiques en sombre) */
  --vif-lilas: #7b66f0;
  --vif-menthe: #2fb57a;
  --vif-peche: #ff8f5e;
  --vif-citron: #f2c230;
  --vif-ciel: #4a9fef;
  --vif-rose: #f06a9b;
}

/* =========================================================
   2. Valeurs brutes : sombre (préférence système ou forcé)
   ========================================================= */
@media (prefers-color-scheme: dark) {
  :root:not([data-theme="light"]) {
    --fond: #15131f;
    --surface: #1e1b2b;
    --surface-2: #282438;
    --trait: #3a3550;
    --encre: #f2eeff;
    --encre-2: #b9b3cf;
    --primaire: #b9a8ff;
    --sur-primaire: #24165e;
    --lilas: #3a2f78;
    --sur-lilas: #e4ddff;
    --menthe: #1c4a35;
    --sur-menthe: #c8f1db;
    --peche: #5c2c17;
    --sur-peche: #ffd8c2;
    --citron: #4a3d06;
    --sur-citron: #ffefa3;
    --ciel: #173d5e;
    --sur-ciel: #cbe6ff;
    --rose: #5a1e36;
    --sur-rose: #ffd1e1;
  }
}
:root[data-theme="dark"] {
  --fond: #15131f;
  --surface: #1e1b2b;
  --surface-2: #282438;
  --trait: #3a3550;
  --encre: #f2eeff;
  --encre-2: #b9b3cf;
  --primaire: #b9a8ff;
  --sur-primaire: #24165e;
  --lilas: #3a2f78;
  --sur-lilas: #e4ddff;
  --menthe: #1c4a35;
  --sur-menthe: #c8f1db;
  --peche: #5c2c17;
  --sur-peche: #ffd8c2;
  --citron: #4a3d06;
  --sur-citron: #ffefa3;
  --ciel: #173d5e;
  --sur-ciel: #cbe6ff;
  --rose: #5a1e36;
  --sur-rose: #ffd1e1;
}

/* =========================================================
   3. Thème Tailwind : les classes lisent les variables ci-dessus
   ========================================================= */
@theme inline {
  /* On retire tout ce qui permettrait d'écrire hors charte */
  --color-*: initial;
  --text-*: initial;
  --radius-*: initial;
  --shadow-*: initial;
  --inset-shadow-*: initial;
  --drop-shadow-*: initial;
  --text-shadow-*: initial;
  --blur-*: initial;
  --ease-*: initial;
  --animate-*: initial;
  --font-*: initial;

  /* Couleurs -> bg-*, text-*, fill-*, stroke-*, ring-*, outline-*, border-* */
  --color-fond: var(--fond);
  --color-surface: var(--surface);
  --color-surface-2: var(--surface-2);
  --color-trait: var(--trait);
  --color-encre: var(--encre);
  --color-encre-2: var(--encre-2);
  --color-primaire: var(--primaire);
  --color-sur-primaire: var(--sur-primaire);
  --color-lilas: var(--lilas);
  --color-sur-lilas: var(--sur-lilas);
  --color-menthe: var(--menthe);
  --color-sur-menthe: var(--sur-menthe);
  --color-peche: var(--peche);
  --color-sur-peche: var(--sur-peche);
  --color-citron: var(--citron);
  --color-sur-citron: var(--sur-citron);
  --color-ciel: var(--ciel);
  --color-sur-ciel: var(--sur-ciel);
  --color-rose: var(--rose);
  --color-sur-rose: var(--sur-rose);
  --color-vif-lilas: var(--vif-lilas);
  --color-vif-menthe: var(--vif-menthe);
  --color-vif-peche: var(--vif-peche);
  --color-vif-citron: var(--vif-citron);
  --color-vif-ciel: var(--vif-ciel);
  --color-vif-rose: var(--vif-rose);

  /* Polices -> font-titre, font-texte */
  --font-titre: var(--police-titre), system-ui, sans-serif;
  --font-texte: var(--police-texte), system-ui, sans-serif;
  --font-mono: ui-monospace, "SFMono-Regular", monospace;

  /* Échelle typographique -> text-* (taille, interligne, approche et graisse en une classe) */
  --text-affiche: 4rem;
  --text-affiche--line-height: 1;
  --text-affiche--letter-spacing: -0.03em;
  --text-affiche--font-weight: 800;
  --text-titre: 2.75rem;
  --text-titre--line-height: 1.05;
  --text-titre--letter-spacing: -0.02em;
  --text-titre--font-weight: 800;
  --text-section: 2rem;
  --text-section--line-height: 2.25rem;
  --text-section--letter-spacing: -0.02em;
  --text-section--font-weight: 800;
  --text-carte: 1.375rem;
  --text-carte--line-height: 1.75rem;
  --text-carte--letter-spacing: -0.01em;
  --text-carte--font-weight: 700;
  --text-chiffre: 2.25rem;
  --text-chiffre--line-height: 1;
  --text-chiffre--letter-spacing: -0.02em;
  --text-chiffre--font-weight: 800;
  --text-corps-l: 1.0625rem;
  --text-corps-l--line-height: 1.625rem;
  --text-corps-l--font-weight: 500;
  --text-corps: 0.875rem;
  --text-corps--line-height: 1.25rem;
  --text-corps--font-weight: 500;
  --text-bouton: 0.9375rem;
  --text-bouton--line-height: 1;
  --text-bouton--font-weight: 700;
  --text-etiquette: 0.8125rem;
  --text-etiquette--line-height: 1rem;
  --text-etiquette--letter-spacing: 0.02em;
  --text-etiquette--font-weight: 700;
  --text-mini: 0.75rem;
  --text-mini--line-height: 1rem;
  --text-mini--font-weight: 600;

  /* Rayons -> rounded-* (rounded-full reste disponible) */
  --radius-xs: 0.5rem;
  --radius-s: 0.75rem;
  --radius-m: 1rem;
  --radius-champ: 1.125rem;
  --radius-l: 1.5rem;
  --radius-xl: 2rem;
  --radius-xxl: 2.5rem;
  --radius-goutte: 2.25rem 2.25rem 2.25rem 0.625rem;
  --radius-arche: 999px 999px 1rem 1rem;

  /* Courbes -> ease-* ; durées : duration-200, duration-350, duration-500, duration-700 */
  --ease-linear: linear;
  --ease-ressort-rapide: cubic-bezier(0.42, 1.67, 0.21, 0.9);
  --ease-ressort: cubic-bezier(0.38, 1.21, 0.22, 1);
  --ease-ressort-lent: cubic-bezier(0.39, 1.29, 0.35, 0.98);
  --ease-effet: cubic-bezier(0.31, 0.94, 0.34, 1);
  --ease-chargement: cubic-bezier(0.5, 0, 0.3, 1);

  /* Animations -> animate-* */
  --animate-tourne: tourne 22s linear infinite;
  --animate-tourne-lent: tourne 40s linear infinite;
  --animate-goutte:
    goutte 11s ease-in-out infinite, derive 14s ease-in-out infinite;
  --animate-derive: derive 9s ease-in-out infinite;
  --animate-saute: saute 3.2s cubic-bezier(0.38, 1.21, 0.22, 1) infinite;
  --animate-pulse: pulse 2.4s cubic-bezier(0.38, 1.21, 0.22, 1) infinite;
  --animate-vague: vague 1.2s linear infinite;
  --animate-chargement: tourne 1.6s cubic-bezier(0.5, 0, 0.3, 1) infinite;
  --animate-monte: monte 700ms cubic-bezier(0.38, 1.21, 0.22, 1) backwards;
  --animate-apparait: apparait 600ms cubic-bezier(0.42, 1.67, 0.21, 0.9)
    backwards;
  --animate-pousse: pousse 1s cubic-bezier(0.39, 1.29, 0.35, 0.98) backwards;
  --animate-arc: arc 1.1s cubic-bezier(0.38, 1.21, 0.22, 1) backwards;
  --animate-gelee: gelee 600ms cubic-bezier(0.42, 1.67, 0.21, 0.9);
  --animate-sonne: sonne 700ms cubic-bezier(0.42, 1.67, 0.21, 0.9);

  @keyframes tourne {
    to {
      transform: rotate(360deg);
    }
  }
  @keyframes goutte {
    0%,
    100% {
      border-radius: 62% 38% 46% 54% / 55% 45% 55% 45%;
    }
    33% {
      border-radius: 40% 60% 70% 30% / 40% 60% 40% 60%;
    }
    66% {
      border-radius: 55% 45% 30% 70% / 60% 35% 65% 40%;
    }
  }
  @keyframes derive {
    0%,
    100% {
      transform: translate(0, 0) rotate(0);
    }
    50% {
      transform: translate(16px, -14px) rotate(10deg);
    }
  }
  @keyframes saute {
    0%,
    100% {
      transform: translateY(0) scale(1, 1);
    }
    40% {
      transform: translateY(-22px) scale(0.92, 1.08);
    }
    70% {
      transform: translateY(0) scale(1.12, 0.88);
    }
  }
  @keyframes pulse {
    0%,
    100% {
      transform: scale(1);
    }
    50% {
      transform: scale(1.35);
    }
  }
  @keyframes vague {
    to {
      transform: translateX(-20px);
    }
  }
  @keyframes monte {
    from {
      opacity: 0;
      transform: translateY(28px) scale(0.97);
    }
  }
  @keyframes apparait {
    from {
      opacity: 0;
      transform: scale(0.7);
    }
  }
  @keyframes pousse {
    from {
      transform: scaleY(0);
    }
  }
  @keyframes arc {
    from {
      stroke-dasharray: 0 252;
    }
  }
  @keyframes gelee {
    0% {
      transform: scale(1);
    }
    30% {
      transform: scale(1.28, 0.78);
    }
    60% {
      transform: scale(0.9, 1.14);
    }
    100% {
      transform: scale(1);
    }
  }
  @keyframes sonne {
    0%,
    100% {
      transform: rotate(0);
    }
    25% {
      transform: rotate(18deg);
    }
    55% {
      transform: rotate(-14deg);
    }
    80% {
      transform: rotate(6deg);
    }
  }
}

/* =========================================================
   4. Utilitaires maison
   ========================================================= */

/* Réaction rapide (boutons, puces, interrupteurs) :
   la forme et la position rebondissent, la couleur glisse. */
@utility reagit {
  transition:
    border-radius 350ms var(--ease-ressort-rapide),
    transform 350ms var(--ease-ressort-rapide),
    padding 350ms var(--ease-ressort-rapide),
    gap 350ms var(--ease-ressort-rapide),
    width 350ms var(--ease-ressort-rapide),
    height 350ms var(--ease-ressort-rapide),
    top 350ms var(--ease-ressort-rapide),
    left 350ms var(--ease-ressort-rapide),
    background-color 200ms var(--ease-effet),
    color 200ms var(--ease-effet),
    box-shadow 200ms var(--ease-effet);
}

/* Réaction douce (cartes, champs, panneaux). */
@utility reagit-doux {
  transition:
    border-radius 500ms var(--ease-ressort-rapide),
    transform 500ms var(--ease-ressort-rapide),
    background-color 200ms var(--ease-effet),
    color 200ms var(--ease-effet),
    box-shadow 200ms var(--ease-effet);
}

/* Épaisseur de trait SVG (segments d'anneau). */
@utility reagit-trait {
  transition: stroke-width 350ms var(--ease-ressort-rapide);
}

/* Anneau de focus commun à tout élément interactif. */
@utility focus-anneau {
  &:focus-visible {
    outline: 3px solid var(--color-primaire);
    outline-offset: 3px;
  }
}

/* =========================================================
   5. Base
   ========================================================= */
@layer base {
  body {
    background: var(--color-fond);
    color: var(--color-encre);
    font-family: var(--font-texte);
    -webkit-font-smoothing: antialiased;
  }
  .tabular {
    font-variant-numeric: tabular-nums;
  }
}

/* OBLIGATOIRE : respect de la réduction des mouvements */
@media (prefers-reduced-motion: reduce) {
  *,
  *::before,
  *::after {
    animation: none !important;
    transition-duration: 0.01ms !important;
  }
}
```

Espacements et tailles : l'échelle par défaut de Tailwind v4 (pas de 4 px) est conservée
(`p-7` = 28 px, `h-12` = 48 px, `h-13` = 52 px, `w-26` = 104 px). Points de rupture par défaut
(`md:` = 768 px, variante `max-md:` pour le mobile).

---

## 3. Couleurs : rôles et usages

| Famille | Fond        | Encre             | Vif            | Rôle                                           |
| ------- | ----------- | ----------------- | -------------- | ---------------------------------------------- |
| Lilas   | `bg-lilas`  | `text-sur-lilas`  | `*-vif-lilas`  | Identité, navigation active, bandeau d'accueil |
| Menthe  | `bg-menthe` | `text-sur-menthe` | `*-vif-menthe` | Succès, collecte, progression, état activé     |
| Pêche   | `bg-peche`  | `text-sur-peche`  | `*-vif-peche`  | Création (bouton flottant), rendez-vous        |
| Citron  | `bg-citron` | `text-sur-citron` | `*-vif-citron` | Signature, échéance proche                     |
| Ciel    | `bg-ciel`   | `text-sur-ciel`   | `*-vif-ciel`   | Encours, information                           |
| Rose    | `bg-rose`   | `text-sur-rose`   | `*-vif-rose`   | Erreur, alerte                                 |

| Neutre    | Classe type                     | Usage                                   |
| --------- | ------------------------------- | --------------------------------------- |
| Fond      | `bg-fond`                       | Fond de page                            |
| Surface   | `bg-surface`                    | Cartes, recherche                       |
| Surface 2 | `bg-surface-2`                  | Survol, cartes imbriquées, champs       |
| Trait     | `ring-trait`                    | Contours                                |
| Encre     | `text-encre`                    | Texte principal                         |
| Encre 2   | `text-encre-2`                  | Texte secondaire                        |
| Primaire  | `bg-primaire text-sur-primaire` | Action principale, valeur mise en avant |

Règles :

- Une carte porte **un seul** pastel ; deux cartes voisines n'ont pas le même.
- Les teintes `vif-*` servent aux graphiques, pastilles et formes décoratives, **jamais** comme
  fond de texte.
- Une information ne repose jamais sur la seule couleur (libellé, icône ou position la double).
- Contrastes : paire fond / encre ≥ 7:1 ; `text-encre-2` sur `bg-fond` ≥ 7:1.

Table de tons à utiliser quand un ton circule en donnée (règle 0.2.6) :

```ts
export const TONS = {
  lilas: {
    fond: "bg-lilas",
    encre: "text-sur-lilas",
    remplissage: "fill-lilas",
    vif: "fill-vif-lilas",
  },
  menthe: {
    fond: "bg-menthe",
    encre: "text-sur-menthe",
    remplissage: "fill-menthe",
    vif: "fill-vif-menthe",
  },
  peche: {
    fond: "bg-peche",
    encre: "text-sur-peche",
    remplissage: "fill-peche",
    vif: "fill-vif-peche",
  },
  citron: {
    fond: "bg-citron",
    encre: "text-sur-citron",
    remplissage: "fill-citron",
    vif: "fill-vif-citron",
  },
  ciel: {
    fond: "bg-ciel",
    encre: "text-sur-ciel",
    remplissage: "fill-ciel",
    vif: "fill-vif-ciel",
  },
  rose: {
    fond: "bg-rose",
    encre: "text-sur-rose",
    remplissage: "fill-rose",
    vif: "fill-vif-rose",
  },
} as const;
export type Ton = keyof typeof TONS;
```

Les chaînes de classes sont écrites en entier (jamais `` `bg-${ton}` ``) : Tailwind ne détecte
que les classes complètes présentes dans le code.

---

## 4. Typographie

| Rôle        | Classes                           | Rendu                  |
| ----------- | --------------------------------- | ---------------------- |
| Affiche     | `font-titre text-affiche`         | 64 / 64, 800, -0,03 em |
| Titre       | `font-titre text-titre`           | 44 / 46, 800, -0,02 em |
| Section     | `font-titre text-section`         | 32 / 36, 800, -0,02 em |
| Carte       | `font-titre text-carte`           | 22 / 28, 700, -0,01 em |
| Chiffre clé | `font-titre text-chiffre tabular` | 36 / 36, 800, -0,02 em |
| Corps large | `text-corps-l`                    | 17 / 26, 500           |
| Corps       | `text-corps`                      | 14 / 20, 500           |
| Secondaire  | `text-corps text-encre-2`         | 14 / 20, 500           |
| Bouton      | `text-bouton`                     | 15, 700                |
| Étiquette   | `text-etiquette`                  | 13 / 16, 700, +0,02 em |
| Mini        | `text-mini`                       | 12 / 16, 600           |

- Chaque classe `text-*` fixe déjà taille, interligne, approche et graisse : ne pas ajouter de
  `font-bold`, `leading-*` ou `tracking-*` par-dessus.
- Chiffres : toujours `tabular`.
- Pas de `uppercase`.
- Mobile : `text-titre max-md:text-section`, `text-affiche max-md:text-titre`.
- Rappel 0.1 : `text-etiquette` et le texte secondaire ne servent **que** si ce texte a été
  demandé.

---

## 5. Formes et rayons

| Classe           | Usage                                        |
| ---------------- | -------------------------------------------- |
| `rounded-xs`     | Coins internes d'un groupe de boutons reliés |
| `rounded-s`      | Bouton à l'appui, pastille d'heure           |
| `rounded-m`      | Bouton au survol                             |
| `rounded-champ`  | Champ au repos                               |
| `rounded-l`      | Carte imbriquée, bouton flottant             |
| `rounded-xl`     | Carte, champ au focus                        |
| `rounded-xxl`    | Bandeau, bloc de page                        |
| `rounded-full`   | Bouton au repos, recherche, puce choisie     |
| `rounded-goutte` | Carte survolée                               |
| `rounded-arche`  | Barre de graphique survolée                  |

**Les rayons changent selon l'état** : c'est le premier signal de réaction (section 6.2).

---

## 6. Mouvement

### 6.1 Courbes et durées

| Courbe                | Durée          | Pour                                    |
| --------------------- | -------------- | --------------------------------------- |
| `ease-ressort-rapide` | `duration-350` | Boutons, puces, interrupteurs, icônes   |
| `ease-ressort`        | `duration-500` | Cartes, panneaux, menus, morphing       |
| `ease-ressort-lent`   | `duration-700` | Entrées de page, graphiques             |
| `ease-effet`          | `duration-200` | Couleur, opacité, contour (sans rebond) |

Règle (héritée de M3 Expressive) : **ce qui bouge ou change de taille rebondit, ce qui change
de couleur glisse.** Les utilitaires `reagit` et `reagit-doux` appliquent déjà cette règle :
les préférer à `transition-*` + `ease-*`.

### 6.2 Réactions aux gestes

| Élément         | Repos              | Survol                                      | Appui                              | Choisi / actif                        |
| --------------- | ------------------ | ------------------------------------------- | ---------------------------------- | ------------------------------------- |
| Bouton          | `rounded-full`     | `hover:rounded-m`                           | `active:scale-94 active:rounded-s` |                                       |
| Bouton flottant | `rounded-l`        | `hover:rounded-full`, icône pivote          | `active:scale-92`                  |                                       |
| Bouton icône    | `rounded-full`     | `hover:rounded-s`, icône tinte              | `active:scale-90`                  |                                       |
| Puce            | `rounded-xs`       | `hover:rounded-s`                           |                                    | `rounded-full`, coche qui pousse      |
| Groupe relié    | coins `rounded-xs` |                                             | `active:scale-94`                  | `rounded-full` primaire, s'élargit    |
| Interrupteur    | pouce `size-5`     |                                             | pouce s'étire (`w-7`)              | pouce `size-7`, glisse                |
| Carte cliquable | `rounded-xl`       | `hover:rounded-goutte hover:-translate-y-1` |                                    |                                       |
| Champ           | `rounded-champ`    |                                             |                                    | focus : `rounded-xl`, anneau primaire |
| Rail            |                    | indicateur à 75 %                           |                                    | indicateur plein, icône « gelée »     |

### 6.3 Entrées

- Blocs de page : `animate-monte`, cascade de 60 ms (`style={{ animationDelay: \`${i * 60}ms\` }}`).
- Éléments de liste ou de grille : `animate-apparait`, cascade de 60 ms.
- Barres de graphique : `animate-pousse origin-bottom`, cascade de 70 ms.
- Arcs d'anneau : `animate-arc`, cascade de 90 ms.

### 6.4 Animations ambiantes : où et combien

- **Uniquement** dans les zones d'accueil : bandeau du tableau de bord, en-tête de page, état
  vide, chargement.
- **Cinq** éléments animés visibles au plus, jamais derrière un texte long.
- Toujours `aria-hidden="true"` et `pointer-events-none` sur le décor.
- Le décor ne porte **jamais** de texte.

| Animation | Classe / outil                          | Durée             |
| --------- | --------------------------------------- | ----------------- |
| Morphing  | `useMorph` (section 7)                  | 9 à 14 s / boucle |
| Rotation  | `animate-tourne`, `animate-tourne-lent` | 22 s, 40 s / tour |
| Goutte    | `animate-goutte`                        | 11 s              |
| Dérive    | `animate-derive`                        | 9 s               |
| Rebond    | `animate-saute`                         | 3,2 s             |
| Vague     | `animate-vague`                         | 1,2 s             |
| Pulsation | `animate-pulse`                         | 2,4 s             |

N'animer que `transform`, `opacity`, `border-radius`, `stroke-dasharray` et `d`.

---

## 7. Bibliothèque de formes (code complet)

Reprise de la bibliothèque de formes de M3 Expressive : neuf formes construites en un tracé
fermé de 96 points autour d'un cercle dont le rayon ondule. Même nombre de points : chacune
**se transforme** en n'importe quelle autre.

| Nom       | Clé         | Lobes | Amplitude | Profil      |
| --------- | ----------- | ----- | --------- | ----------- |
| Cercle    | `cercle`    | 0     | 0         |             |
| Biscuit 4 | `cookie4`   | 4     | 9 %       | cosinus     |
| Biscuit 7 | `cookie7`   | 7     | 7,5 %     | cosinus     |
| Biscuit 9 | `cookie9`   | 9     | 6 %       | cosinus     |
| Soleil    | `soleil`    | 12    | 10 %      | rayons fins |
| Fleur     | `fleur`     | 8     | 13 %      | pétales     |
| Trèfle    | `trefle`    | 4     | 22 %      | pétales     |
| Pentagone | `pentagone` | 5     | 9 %       | cosinus     |
| Triangle  | `triangle`  | 3     | 13 %      | cosinus     |

`lib/formes.ts` :

```ts
"use client";
import { useEffect, useRef } from "react";

// Formes : tracés SVG (viewBox 0 0 100 100) de 96 points, morphables entre eux.
export const FORMES = {
  cercle: { n: 0, a: 0 },
  cookie4: { n: 4, a: 0.09 },
  cookie7: { n: 7, a: 0.075 },
  cookie9: { n: 9, a: 0.06 },
  soleil: { n: 12, a: 0.1, rayon: true },
  fleur: { n: 8, a: 0.13, petale: true },
  trefle: { n: 4, a: 0.22, petale: true },
  pentagone: { n: 5, a: 0.09 },
  triangle: { n: 3, a: 0.13 },
} as const;
export type NomForme = keyof typeof FORMES;

export function forme(nom: NomForme): string {
  const cfg: { n: number; a: number; rayon?: boolean; petale?: boolean } =
    FORMES[nom];
  const N = 96;
  const pts: string[] = [];
  for (let i = 0; i < N; i++) {
    const t = (i / N) * Math.PI * 2 - Math.PI / 2;
    let f = 0;
    if (cfg.n) {
      const c = Math.cos(cfg.n * t);
      if (cfg.petale) f = 2 * Math.abs(Math.cos((cfg.n * t) / 2)) - 1;
      else if (cfg.rayon) f = 2 * Math.pow((c + 1) / 2, 3) - 1;
      else f = c;
    }
    const r = (47 * (1 + cfg.a * f)) / (1 + cfg.a);
    pts.push(
      `${(50 + r * Math.cos(t)).toFixed(2)} ${(50 + r * Math.sin(t)).toFixed(2)}`,
    );
  }
  return `M${pts.join("L")}Z`;
}

// Morphing en boucle d'un <path> à travers une suite de formes.
// Chaque forme tient la moitié de son créneau, puis se transforme en ressort.
export function useMorph(suite: NomForme[], duree = 12000) {
  const ref = useRef<SVGPathElement>(null);
  useEffect(() => {
    const el = ref.current;
    if (!el?.animate) return;
    if (matchMedia("(prefers-reduced-motion: reduce)").matches) return;
    const n = suite.length;
    const frames: Keyframe[] = [];
    [...suite, suite[0]].forEach((nom, i) => {
      const d = `path('${forme(nom)}')`;
      if (i < n) {
        frames.push({ d, offset: i / n, easing: "linear" });
        frames.push({
          d,
          offset: (i + 0.5) / n,
          easing: "cubic-bezier(.38,1.21,.22,1)",
        });
      } else frames.push({ d, offset: 1 });
    });
    const anim = el.animate(frames, { duration: duree, iterations: Infinity });
    return () => anim.cancel();
  }, [suite.join(), duree]);
  return ref;
}

// Onde (progression ondulée, décor) : longueur, longueur d'onde, amplitude.
export function onde(longueur: number, lo = 20, amp = 4): string {
  let d = `M2 ${amp + 2}`;
  for (let x = 0; x < longueur; x += lo)
    d += ` q${lo / 4} ${-amp} ${lo / 2} 0 t${lo / 2} 0`;
  return d;
}
```

Composant `Forme` :

```tsx
export function Forme({
  nom,
  className,
}: {
  nom: NomForme;
  className: string;
}) {
  return (
    <svg viewBox="0 0 100 100" aria-hidden="true" className={className}>
      <path d={forme(nom)} />
    </svg>
  );
}

// Usage : la couleur passe par une classe fill-*
<Forme nom="trefle" className="size-12 fill-menthe" />;
```

Usages autorisés : avatar de client, logo, décor d'accueil, coin de carte d'indicateur,
indicateur de chargement.

---

## 8. Composants (recettes Tailwind)

Les chaînes de classes ci-dessous sont **la** référence. Les recopier telles quelles, en ne
changeant que la paire de ton (`bg-ciel text-sur-ciel` → `bg-menthe text-sur-menthe`).

### 8.1 Boutons

```ts
export const bouton = {
  base: "reagit focus-anneau group inline-flex items-center justify-center gap-2 h-12 px-6 rounded-full font-texte text-bouton cursor-pointer hover:rounded-m active:scale-94 active:rounded-s disabled:bg-surface-2 disabled:text-encre-2 disabled:cursor-not-allowed disabled:scale-100 disabled:rounded-full",
  plein: "bg-primaire text-sur-primaire",
  tonal: "bg-lilas text-sur-lilas",
  contour:
    "bg-transparent text-primaire ring-2 ring-inset ring-trait hover:ring-primaire",
  texte: "bg-transparent text-primaire px-3 hover:bg-surface-2",
  xs: "h-8 px-3 text-etiquette",
  s: "h-10 px-4 text-corps",
  l: "h-16 px-8",
  xl: "h-22 px-10 font-titre text-carte hover:rounded-xl",
};
// Icône qui avance au survol :
// <svg className="size-5 transition-transform duration-350 ease-ressort-rapide group-hover:translate-x-1" … />
```

- Un seul bouton `plein` par zone.
- Bouton qui charge : il affiche l'indicateur de forme (8.9) en petit à la place de son icône
  et passe `disabled`. Jamais de libellé « Chargement… ».

### 8.2 Bouton icône

```tsx
<button
  aria-label="Notifications"
  className="reagit focus-anneau group grid place-items-center size-12 rounded-full bg-surface-2 text-encre cursor-pointer hover:rounded-s active:scale-90"
>
  <svg className="size-6 group-hover:animate-sonne" … />
</button>
// Variante pleine : bg-primaire text-sur-primaire
```

`aria-label` obligatoire.

### 8.3 Bouton flottant

```tsx
<button className="reagit focus-anneau group inline-flex items-center gap-3 h-18 pl-6 pr-7 rounded-l bg-peche text-sur-peche font-titre text-corps-l font-extrabold cursor-pointer hover:rounded-full active:scale-92">
  <svg className="size-6 transition-transform duration-700 ease-ressort-rapide group-hover:rotate-180" … />
  Nouveau client
</button>
// Carré : size-24 justify-center p-0 rounded-xl bg-menthe text-sur-menthe, aria-label obligatoire
```

### 8.4 Groupe de boutons reliés

```tsx
<div role="group" aria-label="Période" className="inline-flex gap-1">
  {options.map((o, i) => (
    <button
      key={o.id}
      aria-pressed={o.id === choix}
      onClick={() => setChoix(o.id)}
      className={[
        "reagit focus-anneau h-12 px-5 rounded-xs bg-surface-2 text-encre text-bouton cursor-pointer active:scale-94",
        "aria-pressed:rounded-full aria-pressed:px-7 aria-pressed:bg-primaire aria-pressed:text-sur-primaire",
        i === 0 ? "rounded-l-full" : "",
        i === options.length - 1 ? "rounded-r-full" : "",
      ].join(" ")}
    >
      {o.libelle}
    </button>
  ))}
</div>
```

L'élément choisi s'arrondit et s'élargit, ce qui pousse ses voisins.

### 8.5 Puces de filtre

```tsx
<button
  aria-pressed={actif}
  onClick={basculer}
  className="reagit focus-anneau group inline-flex items-center gap-0 h-9 px-4 rounded-xs bg-transparent text-encre-2 ring-2 ring-inset ring-trait text-etiquette cursor-pointer hover:rounded-s aria-pressed:rounded-full aria-pressed:gap-2 aria-pressed:bg-lilas aria-pressed:text-sur-lilas aria-pressed:ring-0"
>
  <svg
    className="reagit h-5 w-0 overflow-hidden shrink-0 group-aria-pressed:w-5"
    viewBox="0 0 24 24"
    fill="none"
    stroke="currentColor"
    strokeWidth={2.6}
    strokeLinecap="round"
    strokeLinejoin="round"
    aria-hidden="true"
  >
    <path d="M5 12l5 5 9-10" />
  </svg>
  {libelle}
</button>
```

### 8.6 Interrupteur

```tsx
<button
  role="switch"
  aria-checked={actif}
  aria-label={libelle}
  onClick={basculer}
  className="reagit focus-anneau group relative w-16 h-9 rounded-full bg-surface-2 ring-2 ring-inset ring-trait cursor-pointer aria-checked:bg-primaire aria-checked:ring-0"
>
  <span className="reagit absolute top-2 left-2 size-5 rounded-full bg-encre-2 group-active:w-7 group-aria-checked:top-1 group-aria-checked:left-1 group-aria-checked:size-7 group-aria-checked:translate-x-7 group-aria-checked:bg-sur-primaire" />
</button>
```

### 8.7 Champs

```tsx
<div className="flex flex-col gap-2">
  <label htmlFor="nom" className="text-etiquette text-encre-2">
    Nom du client
  </label>
  <input
    id="nom"
    aria-invalid={!!erreur}
    className="reagit-doux h-14 px-5 rounded-champ bg-surface-2 text-corps-l font-bold text-encre outline-none placeholder:text-encre-2 focus:rounded-xl focus:bg-surface focus:ring-2 focus:ring-inset focus:ring-primaire aria-invalid:bg-rose aria-invalid:ring-2 aria-invalid:ring-inset aria-invalid:ring-sur-rose"
  />
  {erreur && <small className="text-mini text-sur-rose">{erreur}</small>}
</div>
```

Recherche :

```tsx
<label className="reagit-doux flex items-center gap-3 h-13 px-5 rounded-full bg-surface text-encre-2 focus-within:rounded-champ focus-within:ring-2 focus-within:ring-inset focus-within:ring-primaire">
  <svg className="size-5" … aria-hidden="true" />
  <input type="search" aria-label="Rechercher" className="flex-1 min-w-0 bg-transparent outline-none text-corps text-encre placeholder:text-encre-2" />
</label>
```

Libellé toujours au-dessus. Un texte sous un champ n'existe que pour une erreur ou s'il a été
demandé.

### 8.8 Cartes

```tsx
// Carte standard
<section className="flex flex-col gap-5 min-w-0 p-7 rounded-xl bg-surface animate-monte">…</section>

// Carte cliquable
<a className="reagit-doux focus-anneau flex flex-col gap-5 p-7 rounded-xl bg-surface hover:rounded-goutte hover:-translate-y-1">…</a>

// Carte d'indicateur : paire de ton + forme en coin
<article className="reagit-doux group flex flex-col gap-3 min-h-43 p-6 rounded-xl bg-ciel text-sur-ciel hover:rounded-goutte hover:-translate-y-1">
  <div className="flex items-start justify-between gap-2">
    <p className="text-etiquette">{libelle}</p>
    <Forme nom="cookie4" className="size-11 shrink-0 fill-vif-ciel transition-transform duration-700 ease-ressort-rapide group-hover:rotate-72 group-hover:scale-120" />
  </div>
  <p className="mt-auto font-titre text-chiffre tabular">{valeur}</p>
</article>

// Bandeau d'accueil : seule zone où vit le décor animé
<section className="relative overflow-hidden grid grid-cols-1 md:grid-cols-2 gap-6 p-10 max-md:p-7 rounded-xxl max-md:rounded-xl bg-lilas text-sur-lilas animate-monte">
  <div className="relative z-10 flex flex-col items-start gap-4">…contenu demandé…</div>
  <div aria-hidden="true" className="relative min-h-60 max-md:min-h-42 pointer-events-none">
    {/* 5 éléments au plus */}
    <svg viewBox="0 0 100 100" className="absolute right-4 top-0 size-56 animate-tourne-lent fill-peche"><path ref={morph} d={forme("cookie9")} /></svg>
    <div className="absolute left-1/16 -bottom-16 size-32 bg-menthe animate-goutte" />
    <div className="absolute left-1/4 top-6 size-12 rounded-full bg-citron animate-saute" />
    <Forme nom="soleil" className="absolute right-56 top-32 size-18 fill-ciel animate-tourne" />
  </div>
</section>
// const morph = useMorph(["cookie9", "trefle", "soleil", "fleur", "cookie7", "pentagone"], 14000);
```

Le texte du bandeau est **uniquement** celui demandé.

### 8.9 Progression et chargement

```tsx
// Linéaire ondulée : vague qui défile + reste plat + point d'arrêt
<div role="progressbar" aria-valuenow={pct} aria-valuemin={0} aria-valuemax={100} className="flex items-center gap-2 h-4 text-primaire">
  <div className="h-4 overflow-hidden shrink-0" style={{ width: `${pct}%` }}>
    <svg width="540" height="16" className="block animate-vague stroke-primaire" fill="none" aria-hidden="true">
      <path d={onde(540, 20, 5)} strokeWidth={5} strokeLinecap="round" />
    </svg>
  </div>
  <div className="flex-1 h-1 rounded-full bg-lilas" />
  <span className="size-1 rounded-full bg-primaire" />
</div>

// Indicateur de forme : forme primaire qui morphe en tournant, sur un carré lilas
<div role="status" aria-label="Chargement" className="grid place-items-center size-22 rounded-xl bg-lilas">
  <svg viewBox="0 0 100 100" className="size-14 animate-chargement fill-primaire" aria-hidden="true">
    <path ref={chargement} d={forme("cookie7")} />
  </svg>
</div>
// const chargement = useMorph(["cookie7", "soleil", "trefle", "pentagone", "fleur", "cookie4", "triangle"], 4900);
```

### 8.10 Navigation (rail)

```tsx
<nav aria-label="Navigation principale" className="flex flex-col items-center gap-3 w-26 shrink-0 py-6 max-md:fixed max-md:inset-x-0 max-md:bottom-0 max-md:w-full max-md:flex-row max-md:justify-around max-md:py-2 max-md:bg-fond">
  {rubriques.map((r) => (
    <a
      key={r.href}
      href={r.href}
      aria-current={r.actif ? "page" : undefined}
      data-actif={r.actif || undefined}
      className="focus-anneau group flex flex-col items-center gap-1 w-20 max-md:w-14 py-1 text-mini text-encre-2 data-actif:text-encre"
    >
      <span className="relative grid place-items-center w-14 h-8 rounded-full before:absolute before:inset-0 before:rounded-full before:bg-surface-2 before:scale-x-0 before:transition-transform before:duration-500 before:ease-ressort-rapide group-hover:before:scale-x-75 group-data-actif:before:scale-x-100 group-data-actif:before:bg-lilas group-data-actif:text-sur-lilas">
        <svg className="relative size-6 group-data-actif:animate-gelee" … aria-hidden="true" />
      </span>
      {r.libelle}
    </a>
  ))}
</nav>
```

Logo (au-dessus du rail, masqué sur mobile) : `Forme` primaire qui morphe
(`useMorph(["cookie9", "fleur", "soleil", "cookie4"], 9000)`) avec l'initiale en
`font-titre text-carte text-sur-primaire` par-dessus.

### 8.11 Avatars

```tsx
<div
  className={`relative grid place-items-center size-12 shrink-0 font-titre text-bouton font-extrabold ${TONS[ton].encre}`}
>
  <svg
    viewBox="0 0 100 100"
    aria-hidden="true"
    className={`absolute inset-0 size-full transition-transform duration-700 ease-ressort-rapide group-hover:rotate-90 group-hover:scale-110 ${TONS[ton].remplissage}`}
  >
    <path d={forme(nomForme)} />
  </svg>
  <span className="relative">{initiales}</span>
</div>
```

Le parent (ligne de liste, carte) porte `group`.

### 8.12 Ligne de liste

```tsx
<li className="reagit-doux group flex items-center gap-4 -mx-3 px-3 py-2.5 rounded-l hover:bg-surface-2 hover:rounded-xl">
  {/* Avatar 8.11 */}
  <div className="flex-1 min-w-0 flex flex-col gap-0.5">
    <span className="truncate text-corps-l font-bold">{nom}</span>
    <span className="text-corps text-encre-2">{detail}</span>
  </div>
  <span
    className={`px-3 py-2 rounded-s font-titre text-bouton font-extrabold tabular ${TONS[ton].fond} ${TONS[ton].encre}`}
  >
    {heure}
  </span>
</li>
```

`detail` et la pastille d'heure n'existent que si ces données ont été demandées.

---

## 9. Graphiques

- **Barres** : pilules `rounded-champ`, `bg-lilas`, valeur courante `bg-primaire` ; survol
  `hover:rounded-arche hover:bg-vif-lilas` ; entrée `animate-pousse origin-bottom`.
- **Anneau** : `viewBox 0 0 100 100`, `r = 40`, épaisseur 13, extrémités rondes, 4 px d'écart,
  teintes `stroke-vif-*` ; survol épaisseur 18 ; entrée `animate-arc`.
- **Légende** : carré `size-3.5 rounded-xs` qui devient `rounded-full rotate-45` au survol.
- Pas de grille ni d'axe quand les valeurs sont écrites. **Pas de titre ni de sous-titre de
  graphique non demandé.**
- Chaque graphique porte un `aria-label` qui énonce ses valeurs.

```tsx
// Barre (hauteur calculée : seule valeur autorisée en style)
<div
  className="reagit-doux w-full max-w-16 rounded-champ bg-lilas origin-bottom animate-pousse hover:rounded-arche hover:bg-vif-lilas data-courant:bg-primaire"
  data-courant={estCourant || undefined}
  style={{ height: `${(valeur / max) * 100}%`, animationDelay: `${420 + i * 70}ms` }}
/>

// Segment d'anneau
<circle
  cx={50} cy={50} r={40} fill="none" strokeWidth={13} strokeLinecap="round"
  className="reagit-trait stroke-vif-lilas animate-arc hover:stroke-18"
  strokeDasharray={`${longueur} ${CIRCONFERENCE}`}
  strokeDashoffset={-debut}
  style={{ animationDelay: `${480 + i * 90}ms` }}
/>
```

---

## 10. Mode sombre

Les valeurs sombres sont dans le bloc de la section 2 : préférence système, ou forcées par
`<html data-theme="dark">` (et `data-theme="light"` pour forcer le clair). Les pastels
deviennent des teintes profondes et leurs encres deviennent le pastel clair (la paire
s'inverse) ; le primaire s'éclaircit ; les teintes vives ne changent pas.

**Aucune classe ne change** : `bg-lilas text-sur-lilas` est juste en clair comme en sombre.
**N'utilise jamais `dark:`** pour une couleur. C'est précisément pourquoi aucune couleur ne doit
être écrite en dur.

---

## 11. Accessibilité et performance

- Texte ≥ 4,5:1 partout ; paires pastel / encre ≥ 7:1.
- Cibles ≥ 44 px (`h-12` = 48 px pour les contrôles).
- Vrais éléments : `<button>`, `<a href>`, `<input>` + `<label>`. Jamais de `onClick` sur un
  `<div>`.
- `aria-label` sur tout bouton icône ; `aria-hidden="true"` sur tout décor.
- `focus-anneau` sur tout élément interactif.
- `prefers-reduced-motion` : animations et morphing arrêtés (bloc global + `useMorph`).
- N'animer que `transform`, `opacity`, `border-radius`, `stroke-dasharray` et `d`.

---

## 12. Liste de contrôle finale

Avant de rendre un écran, vérifier **chaque** point. Un seul « non » = corriger avant de rendre.

**Contenu (minimalisme)**

- [ ] Chaque texte affiché a été demandé ou existait déjà. Aucun sous-titre, surtitre,
      description, texte d'aide ou phrase d'accroche ajouté.
- [ ] Aucun badge, compteur, bouton, icône ou séparateur ajouté sans demande.
- [ ] Les libellés fournis sont recopiés mot pour mot.
- [ ] Aucun emoji.

**Couleurs et valeurs (Tailwind)**

- [ ] Recherche de `[` dans les `className` : **zéro résultat**.
- [ ] Recherche de `#`, `rgb(`, `hsl(` hors du bloc `:root` de `globals.css` : **zéro
      résultat**.
- [ ] Aucune classe de la palette par défaut (`white`, `black`, `gray-*`, `slate-*`,
      `violet-*`…), aucun modificateur d'opacité (`/50`), aucun `dark:`.
- [ ] Aucune couleur ni valeur constante dans `style={{}}`.
- [ ] Chaque `bg-<pastel>` est accompagné de son `text-sur-<pastel>`.
- [ ] Tailles de texte, rayons, courbes et animations : uniquement les jetons des sections 2 à 6.
- [ ] Tout nouveau jeton existe en clair, en sombre et dans `@theme`.

**Style**

- [ ] Aucune ombre, aucun flou, aucun dégradé.
- [ ] Chaque élément interactif porte `reagit` ou `reagit-doux`, `focus-anneau`, et change de
      forme au survol / à l'appui.
- [ ] Décor animé seulement en zone d'accueil, cinq éléments au plus, `aria-hidden`.
- [ ] Ce qui bouge rebondit (`ressort-*`), ce qui change de couleur glisse (`effet`).
