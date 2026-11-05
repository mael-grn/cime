-- Migration 0003: Séparation du rôle métier et des privilèges administrateur (toggle indépendant)
-- Schéma propre, élégant et strictement conforme à la 3ème Forme Normale (3FN).
-- Architecture Single-Tenant : aucun identifiant ni nom d'école.

-- 1. Table normalisée des rôles métiers de l'école (3FN)
CREATE TABLE IF NOT EXISTS roles (
    id VARCHAR(50) PRIMARY KEY,
    label VARCHAR(100) NOT NULL UNIQUE,
    description TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- Insertion des rôles métiers initiaux (prof, directrice, cuisinier, personnel, etc.)
INSERT INTO roles (id, label, description) VALUES
    ('DIRECTOR', 'Direction', 'Directeur ou directrice de l''établissement'),
    ('TEACHER', 'Enseignant', 'Professeur ou formateur'),
    ('COOK', 'Cuisinier', 'Personnel de restauration scolaire'),
    ('SECRETARY', 'Secrétaire', 'Secrétariat et accueil administratif'),
    ('SUPERVISOR', 'Vie scolaire', 'Surveillant ou assistant d''éducation'),
    ('STAFF', 'Personnel', 'Personnel technique ou administratif'),
    ('STUDENT', 'Élève', 'Élève ou étudiant inscrit')
ON CONFLICT (id) DO NOTHING;

-- 2. Ajout de la colonne is_admin (toggle indépendant)
ALTER TABLE users ADD COLUMN IF NOT EXISTS is_admin BOOLEAN NOT NULL DEFAULT false;

-- 3. Flaguer les anciens comptes 'ADMIN' comme administrateurs
UPDATE users SET is_admin = true WHERE role::text = 'ADMIN';

-- 4. Conversion de users.role vers VARCHAR(50)
ALTER TABLE users ALTER COLUMN role DROP DEFAULT;
ALTER TABLE users ALTER COLUMN role TYPE VARCHAR(50) USING role::text;
ALTER TABLE users ALTER COLUMN role SET DEFAULT 'TEACHER';

-- 5. Réassignation des anciens rôles textuels 'ADMIN' vers un rôle métier ('DIRECTOR')
UPDATE users SET role = 'DIRECTOR' WHERE role = 'ADMIN';

-- 6. Contrainte de clé étrangère vers la table des rôles
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'fk_users_role'
    ) THEN
        ALTER TABLE users 
            ADD CONSTRAINT fk_users_role 
            FOREIGN KEY (role) REFERENCES roles(id) 
            ON UPDATE CASCADE;
    END IF;
END $$;

-- 7. Indexation
CREATE INDEX IF NOT EXISTS idx_users_is_admin ON users(is_admin);

-- 8. Nettoyage de l'ancien type énuméré si présent
DROP TYPE IF EXISTS user_role;
