# SYSTEM INSTRUCTIONS & PROJECT GUIDELINES - PROJET CIME

> **IMPORTANT :** Ce fichier définit les règles strictes d'architecture, de développement, de sécurité et de workflow pour le projet **CIME**. Tout agent IA ou développeur intervenant sur ce dépôt DOIT impérativement respecter l'intégralité de ces directives sans aucune exception.

---

## 1. IDENTITÉ DU PROJET & MARQUE BLANCHE (WHITE-LABEL)
- **Nom de code du projet :** `cime` (utilisé uniquement pour le dépôt, l'architecture interne et le nommage technique).
- **Nom d'affichage (École) :** L'application est déployée de manière dédiée pour chaque école. Le nom de l'école ne doit **JAMAIS** être codé en dur dans l'application.
- **Source unique de vérité :** Le nom de l'établissement (ainsi que ses métadonnées spécifiques) doit être récupéré **uniquement** depuis les variables d'environnement (ex: `NEXT_PUBLIC_SCHOOL_NAME`, `SCHOOL_NAME`).

---

## 2. ARCHITECTURE GLOBALE (MONOREPO TURBOREPO)
Le projet repose sur une architecture **Monorepo gérée avec Turborepo**, séparant distinctement le site vitrine/marketing et l'application de gestion interne. L'accès aux applications est routé selon le sous-domaine (ex: `www.ecole.fr` vs `app.ecole.fr` ou `intranet.ecole.fr`).

### Structure racine du Monorepo :
```text
cime/
├── apps/
│   ├── marketing/          # Application Next.js - Site public / Marketing
│   └── internal/           # Application Next.js - Gestion interne de l'école (ERP/Intranet)
├── packages/               # Packages partagés (config TypeScript, ESLint, UI commune éventuelle)
├── migrations/             # Fichiers de migrations SQL numérotés
├── turbo.json
└── package.json
```

---

## 3. STACK TECHNIQUE & RÈGLES STRICTES
- **Framework :** Next.js (App Router exclusivement).
- **Langage :** **TypeScript strict uniquement** (`.ts`, `.tsx`). Aucun fichier `.js` ou `.jsx` pur n'est toléré. Le type `any` est formellement interdit (utiliser `unknown` ou définir des interfaces/types précis).
- **Styling :** **Tailwind CSS uniquement**.
  - **Référence Design :** Pour le design et le style de l'application, il faut **toujours absolument respecter le fichier `DESIGN.md`**.
  - Le seul fichier CSS autorisé par application est `global.css` (ou `globals.css`).
  - Ce fichier doit rester pratiquement vide (uniquement les directives `@tailwind` et le reset minimal de base).
  - Aucun module CSS (`.module.css`), styled-components ou CSS-in-JS.
  - **Variables pour couleurs et polices :** Toutes les couleurs et polices doivent obligatoirement provenir de variables (variables de thème / Tailwind), et ne **JAMAIS** être écrites en dur dans le code (aucun code couleur hexadécimal/rgb arbitraire ni police codée en dur).
- **Animations & Transitions :** **Framer Motion exclusivement**.
  - **INTERDICTION** d'utiliser du CSS pur (`@keyframes`, `transition`) ou les classes de transition/animation de Tailwind (`transition-*`, `animate-*`, `duration-*`) pour animer les éléments. Tout doit passer par des composants `<motion.*>` et `AnimatePresence` de `framer-motion`.
- **Base de données :** PostgreSQL distant et conteneurisé (Docker).

---

## 4. STRUCTURE INTERNE DES APPLICATIONS NEXT.JS (POO & MVC)
Chaque application dans `apps/` (`marketing` et `internal`) doit suivre les meilleures pratiques de Next.js combinées à une architecture **Orientée Objet (POO)** et **MVC (Modèle-Vue-Contrôleur)**.

### Arborescence obligatoire d'une application (`apps/[app-name]/src/`) :
```text
src/
├── app/                    # Routing Next.js (App Router)
│   ├── api/                # Route Handlers (Contrôleurs API Next.js)
│   ├── (routes)/           # Pages et Layouts (Vues serveur)
│   ├── layout.tsx          # Layout racine (Server Component)
│   ├── page.tsx            # Page racine (Server Component)
│   └── global.css          # Seul fichier CSS autorisé (quasi vide)
├── components/             # TOUS les composants React sans exception, triés par thématique
│   ├── ui/                 # Boutons, inputs, modales, badges, cartes...
│   ├── forms/              # Formulaires complets et champs spécifiques
│   ├── layout/             # Header, Sidebar, Footer, Navigation...
│   ├── animations/         # Wrappers Framer Motion réutilisables
│   └── [feature]/          # Composants métiers spécifiques à une thématique
├── models/                 # Modèles POO (1 fichier = 1 modèle + logique métier associée)
├── services/               # Services d'appels API (1 fichier = 1 modèle)
├── utils/                  # Fonctions utilitaires pures (formatage, dates, helpers...)
└── test/                   # Tous les tests unitaires et d'intégration de l'application
```

### Détail des couches et responsabilités :

#### A. Routing, SSR & Pages (`src/app/`)
- Utiliser au maximum le système natif de routing de Next.js (`page.tsx`, `layout.tsx`, `loading.tsx`, `error.tsx`).
- **Règle d'or SSR :** Les fichiers `page.tsx` et `layout.tsx` ne doivent **JAMAIS** contenir la directive `'use client'`. Ils doivent rester des **React Server Components (RSC)** purs pour garantir le Server-Side Rendering (SSR), la sécurité et les performances.
- L'interactivité client (`useState`, `useEffect`, événements, Framer Motion) doit être déportée dans des composants enfants importés depuis `src/components/`, qui eux seuls pourront déclarer `'use client'`.

#### B. Composants & Réutilisabilité (`src/components/`)
- **Emplacement unique :** Tous les composants, sans aucune exception, doivent être placés dans `src/components/` et sous-divisés par thématique (`ui/`, `forms/`, `layout/`, etc.). Aucun composant ne doit être créé à la volée dans le dossier `app/`.
- **Principe DRY strict (Don't Repeat Yourself) :** Avant de créer un composant, **toujours vérifier s'il existe déjà un composant pouvant répondre au besoin**, même partiellement. Si un composant existant s'en approche, l'étendre proprement via des props ou des variantes plutôt que d'en créer un nouveau.
- **Retours utilisateurs & Notifications Toast (En bas à droite) :**
  - **INTERDICTION FORMELLE** d'insérer des encadrés ou divs de statut/alerte (« ... enregistré », erreurs de formulaires globaux, messages de succès ou d'échec) directement dans le flux HTML de la page (`<div className="p-3 bg-menthe ...">`).
  - Tous les retours d'action utilisateur (succès, erreurs, avertissements, informations) doivent obligatoirement utiliser le système de notification dédié (`notify` / `NotificationToast`) affiché sous forme de notification flottante en bas à droite de l'écran (`bottom-right`).
  - Ces notifications doivent respecter les paires de couleur de `DESIGN.md` (`menthe` pour succès, `rose` pour erreur, `citron` pour avertissement, `ciel` pour information), comporter des animations et transitions soignées en Framer Motion, et être refermables (dismissibles).

#### C. Modèles & Programmation Orientée Objet (`src/models/`)
- **1 fichier = 1 Modèle** (ex: `Student.ts`, `Course.ts`, `Grade.ts`).
- Les modèles doivent être écrits sous forme de **Classes TypeScript** (POO) respectant l'encapsulation.
- **Logique métier :** Toute la logique métier (calculs, règles de validation métier, transformations d'état, vérifications de droits spécifiques à l'entité) doit résider directement sous forme de méthodes à l'intérieur de la classe du modèle correspondant.

#### D. Services (`src/services/`)
- **1 fichier = 1 Service par Modèle** (ex: `StudentService.ts` associé à `Student.ts`).
- Les services contiennent toutes les fonctions/méthodes permettant de communiquer avec l'API (`/api/...`) ou la couche de données et retournent des instances des classes de `src/models/`.

#### E. API (`src/app/api/`)
- Contient tous les points d'entrée API (Route Handlers `route.ts`), conformément aux standards Next.js App Router.
- Agit comme la couche **Contrôleur** : valide les entrées (ex: avec Zod), vérifie l'authentification/autorisation, instancie ou appelle les Modèles/Services, et renvoie des réponses HTTP standardisées.

#### F. Utilitaires (`src/utils/`)
- Regroupe les fonctions utilitaires génériques et pures (formatage de texte, manipulation de dates, validateurs génériques, constantes techniques) organisées par fichiers thématiques.

---

## 5. BASE DE DONNÉES & MIGRATIONS (SINGLE-TENANT PAR ÉCOLE)
- **Architecture Single-Tenant :** Chaque école dispose de sa propre instance de base de données PostgreSQL isolée.
- **Interdiction de stockage d'identifiant d'école :** Il ne faut **pas** créer de table `schools` ni de colonne `school_id` ou `school_name` dans la base de données.
- **Conception du schéma & 3FN :** Avant d'écrire toute migration, toujours s'assurer que les modifications de la base de données respectent un schéma propre, élégant et strictement conforme à la **3ème Forme Normale (3FN)** (élimination des redondances, atomicité des colonnes, dépendances directes à la clé primaire sans dépendance transitive).
- **Gestion des Migrations (`/migrations`) :**
  - Toutes les modifications de schéma doivent faire l'objet d'un fichier de migration dans le dossier `migrations/`.
  - **Nommage :** Numérotation séquentielle stricte avec préfixe à 4 chiffres et description explicite en snake_case (ex: `0001_init_users_table.sql`, `0002_add_grades_table.sql`).
  - L'agent doit écrire ces fichiers SQL et les appliquer systématiquement lors de l'évolution du modèle de données.
  - Ne jamais modifier une migration déjà appliquée ; toujours créer une nouvelle migration numérotée.

---

## 6. SÉCURITÉ & PROTECTION DES DONNÉES SENSIBLES
Les données manipulées (informations personnelles d'élèves, notes, dossiers scolaires, données financières/administratives) sont **hautement sensibles**.
1. **Validation systématique :** Toute donnée entrante (API, formulaires, URL params) doit être validée et assainie côté serveur avant traitement.
2. **Requêtes paramétrées :** Interdiction absolue de concaténer des chaînes de caractères dans les requêtes SQL (prévention stricte des injections SQL).
3. **Moindre privilège & Exposition minimale :**
   - Ne jamais exposer de données sensibles ou de secrets dans les composants `'use client'`.
   - Filtrer systématiquement les objets retournés par l'API (via des méthodes `.toDTO()` ou `.toJSON()` dans les Modèles) pour ne jamais renvoyer de mots de passe hachés, tokens internes ou métadonnées sensibles.
4. **Authentification & Autorisation (RBAC) :** Vérifier systématiquement la session et les rôles de l'utilisateur sur chaque route API et dans les Server Components avant tout accès aux données.
5. **Variables d'environnement :** Aucun secret dans le code. Seules les variables non sensibles strictement nécessaires au rendu navigateur peuvent être préfixées par `NEXT_PUBLIC_`.

---

## 7. TESTS & QUALITÉ DE CODE (`src/test/`)
- **Emplacement unique :** Tous les tests doivent être placés dans le dossier `src/test/` de l'application concernée (en reflétant la structure : `test/models/`, `test/services/`, `test/api/`, `test/components/`).
- **Obligation de test :** Pour **chaque nouvelle fonctionnalité, modèle, service ou route API**, il est obligatoire d'écrire simultanément :
  1. Les **tests unitaires** correspondants (testant la logique métier des Modèles, les fonctions de `utils/`, et les composants isolés).
  2. Les **tests d'intégration** correspondants (testant l'interaction entre Services, API et composants).
- **Petites modifications (dispense de rejeu complet) :** Pour les **petites modifications** (ex: retouches de style/classes Tailwind, ajustements de positionnement/layout, corrections typographiques ou cosmétiques), il n'est **pas nécessaire de rejouer l'intégralité de la suite de tests du monorepo**. Cibler uniquement le test unitaire du composant concerné ou un contrôle de compilation rapide (`typecheck`) sans alourdir le cycle de développement.
- **Mocking :** Utiliser systématiquement le mocking (mocks de base de données, mocks de `fetch` / appels API externes) pour isoler les tests et garantir leur reproductibilité sans impacter la base de données réelle.
- **Qualité du code :** Code propre, typé, commenté (JSDoc sur les classes et méthodes complexes), respectant les principes SOLID.

---

## 8. SYNCHRONISATION CONTENEURS DOCKER (SI ET SEULEMENT SI DÉJÀ ACTIF)
- **Contrôle préalable obligatoire :** L'agent IA ne doit **JAMAIS** démarrer ou relancer un conteneur Docker si aucun conteneur correspondant n'est déjà en cours d'exécution (`docker ps`). C'est **exclusivement l'utilisateur** qui décide et gère les instances en cours d'exécution.
- **Règle stricte d'alignement :**
  - Si le conteneur applicatif (ex: `cime-backoffice`) est **arrêté / absent** de `docker ps`, l'agent **ne doit pas** exécuter de commande `docker compose ... up` ni tenter de le relancer. L'utilisateur travaille alors en serveur local (ex: `pnpm run dev`).
  - **Uniquement si** le conteneur est **déjà actif et en cours d'exécution** dans `docker ps`, alors l'agent doit le reconstruire/synchroniser au plus vite (`docker compose -f apps/internal/docker-compose.yml up -d --build`) pour refléter le code.
- **Vérification :** Toujours vérifier au préalable l'état via `docker ps` avant toute action Docker.

---

## 9. WORKFLOW GIT STRICT & COHABITATION MULTI-AGENTS
- **Vigilance Multi-Agents (Même répertoire) :**
  - D'autres agents IA ou développeurs peuvent travailler en parallèle sur l'application dans le même espace de travail.
  - **Toujours inspecter `git status` et `git diff`** avant de préparer un commit ou de modifier des fichiers partagés.
  - **INTERDICTION formelle du `git add .` ou `git add -A` aveugle :** Il faut obligatoirement ajouter nommément et individuellement (`git add <fichier>`) uniquement les fichiers concernés par sa propre tâche, afin de ne jamais commiter ni altérer les modifications en cours d'un autre agent.
  - **INTERDICTION formelle d'écraser, de restaurer (`git restore .`) ou de nettoyer (`git clean`)** les modifications non commitées de tiers présentes dans l'arborescence.
- **Branches :**
  - `main` : Branche de **Production**. **INTERDICTION ABSOLUE** de coder, commiter ou merger directement sur `main`.
  - `develop` : Branche de **Développement**. Tout le code doit être écrit et commité exclusivement sur la branche `develop`.
- **Commits :**
  - Faire des commits **réguliers, atomiques et propres** sur `develop` au fil de l'avancement (idéalement selon la convention *Conventional Commits* : `feat:`, `fix:`, `test:`, `refactor:`, `chore:`).
- **Push :**
  - **INTERDICTION de faire un `git push` automatiquement.**
  - Les push sur `origin/develop` ne doivent être effectués **UNIQUEMENT à la demande explicite de l'utilisateur**.

---

## 10. CHECKLIST D'AUTO-VÉRIFICATION POUR L'AGENT IA (AVANT CHAQUE RÉPONSE/COMMIT)
Avant de considérer une tâche comme terminée, l'agent doit valider les points suivants :
- [ ] Suis-je bien sur la branche `develop` ?
- [ ] Ai-je prêté attention aux modifications des autres agents éventuels (aucun `git add .` aveugle, fichiers tiers préservés) ?
- [ ] Si et seulement si le conteneur Docker était déjà actif (`docker ps`), mes modifications y sont-elles bien synchronisées ? (Ne jamais démarrer de conteneur de son propre chef)
- [ ] Pour les petites modifications, ai-je vérifié l'essentiel sans relancer inutilement tous les tests du monorepo ?
- [ ] Tous les fichiers créés sont-ils bien en `.ts` ou `.tsx` sans aucun type `any` ?
- [ ] Mes fichiers `page.tsx` et `layout.tsx` sont-ils bien dépourvus de `'use client'` (SSR préservé) ?
- [ ] Ai-je vérifié les composants existants dans `src/components/` avant d'en créer un nouveau ?
- [ ] Mes nouveaux composants sont-ils bien rangés par thématique dans `src/components/` ?
- [ ] Ai-je utilisé **Framer Motion** (et non Tailwind/CSS) pour toutes les transitions et animations ?
- [ ] Le design et le style respectent-ils scrupuleusement l'intégralité du fichier `DESIGN.md` ?
- [ ] Toutes les couleurs et polices utilisées sont-elles bien issues de variables (aucune valeur en dur) ?
- [ ] La logique métier est-elle bien encapsulée en POO dans `src/models/` et les appels API dans `src/services/` ?
- [ ] Le nom de l'école provient-il exclusivement des variables d'environnement ?
- [ ] Si le schéma DB a changé, ai-je validé la conformité 3FN (schéma propre et élégant) avant de créer et appliquer une migration numérotée dans `migrations/` (sans identifiant d'école) ?
- [ ] Les tests unitaires et d'intégration (avec mocks) ont-ils été écrits dans `src/test/` et passent-ils avec succès ?
- [ ] Les retours d'actions (succès, erreurs) utilisent-ils bien les notifications toast en bas à droite plutôt que des encadrés insérés dans le flux HTML ?
- [ ] Ai-je effectué un commit propre sur `develop` **SANS** faire de `git push` ?