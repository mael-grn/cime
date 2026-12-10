-- Migration 0007: Suppression de la table establishment_settings
-- Le nom de l'école provient exclusivement des variables d'environnement (NEXT_PUBLIC_SCHOOL_NAME / SCHOOL_NAME).
-- Interdiction stricte de stocker un nom ou identifiant d'école en base de données conformément à GEMINI.md.

DROP TABLE IF EXISTS establishment_settings CASCADE;
