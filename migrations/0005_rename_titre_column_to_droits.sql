-- Migration 0005: Renommage de la colonne is_admin en droits dans la table users
-- Schéma propre, élégant et strictement conforme à la 3ème Forme Normale (3FN).
-- Architecture Single-Tenant : aucun identifiant ni nom d'école.

DO $$
BEGIN
    -- Renommage de la colonne si is_admin existe et droits n'existe pas encore
    IF EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'users' AND column_name = 'is_admin'
    ) AND NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'users' AND column_name = 'droits'
    ) THEN
        ALTER TABLE users RENAME COLUMN is_admin TO droits;
    ELSIF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'users' AND column_name = 'droits'
    ) THEN
        ALTER TABLE users ADD COLUMN droits BOOLEAN NOT NULL DEFAULT false;
    END IF;
END $$;

-- Mise à jour de l'index sur la colonne renommée
DROP INDEX IF EXISTS idx_users_is_admin;
CREATE INDEX IF NOT EXISTS idx_users_droits ON users(droits);
