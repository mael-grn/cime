# Migrations de Base de Données - Projet CIME

## Règles strictes d'architecture de données
1. **Architecture Single-Tenant :**
   - Chaque école possède sa propre base de données PostgreSQL dédiée.
   - **INTERDICTION FORMELLE** de créer une table `schools` ou des colonnes `school_id` / `school_name`.
2. **Conventions de nommage :**
   - Préfixe séquentiel strict à 4 chiffres : `0001_description_en_snake_case.sql`.
   - Les fichiers existants ne doivent **JAMAIS** être modifiés une fois appliqués ; créer systématiquement un nouveau fichier de migration incrémental.
3. **Exécution locale :**
   - Les fichiers de ce dossier sont automatiquement exécutés au premier démarrage du conteneur PostgreSQL via `docker compose up -d` grâce au point de montage `/docker-entrypoint-initdb.d`.
