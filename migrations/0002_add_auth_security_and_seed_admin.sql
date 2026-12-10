-- Migration 0002: Sécurité authentification et compte administrateur initial
-- Schéma propre, élégant et strictement conforme à la 3ème Forme Normale (3FN).
-- Architecture Single-Tenant : aucun identifiant ni nom d'école.

ALTER TABLE users 
ADD COLUMN IF NOT EXISTS failed_attempts INT NOT NULL DEFAULT 0,
ADD COLUMN IF NOT EXISTS locked_until TIMESTAMPTZ;

-- Insertion idempotente du compte administrateur avec mot de passe haché (bcrypt cost 12 via pgcrypto)
INSERT INTO users (
    email,
    password_hash,
    first_name,
    last_name,
    role,
    is_active
) VALUES (
    'maelgarnier5@gmail.com',
    crypt('testtest', gen_salt('bf', 12)),
    'Mael',
    'Garnier',
    'ADMIN',
    true
)
ON CONFLICT (email) DO UPDATE SET
    password_hash = crypt('testtest', gen_salt('bf', 12)),
    role = 'ADMIN',
    is_active = true,
    failed_attempts = 0,
    locked_until = NULL;
