-- Migration 0004: Paramètres d'établissement et membres initiaux
-- Architecture Single-Tenant par école (sans table schools ni colonne school_id)
-- Respect strict de la 3ème Forme Normale (3FN).

-- 1. Table des paramètres d'établissement
CREATE TABLE IF NOT EXISTS establishment_settings (
    key VARCHAR(100) PRIMARY KEY,
    value TEXT NOT NULL,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- Insertion de la valeur par défaut pour le nom de l'établissement
INSERT INTO establishment_settings (key, value)
VALUES ('name', 'Campus des Métiers & de l''Excellence')
ON CONFLICT (key) DO NOTHING;

-- 2. Membres initiaux de l'établissement avec différents rôles métiers (prof, cuisinier, directrice, etc.)
INSERT INTO users (
    email,
    password_hash,
    first_name,
    last_name,
    role,
    is_admin,
    is_active
) VALUES 
    (
        'prof.dubois@ecole.fr',
        crypt('testtest', gen_salt('bf', 12)),
        'Marc',
        'Dubois',
        'TEACHER',
        false,
        true
    ),
    (
        'chef.gagnaire@ecole.fr',
        crypt('testtest', gen_salt('bf', 12)),
        'Pierre',
        'Gagnaire',
        'COOK',
        false,
        true
    ),
    (
        'secretariat@ecole.fr',
        crypt('testtest', gen_salt('bf', 12)),
        'Claire',
        'Leroy',
        'SECRETARY',
        false,
        true
    ),
    (
        'surveillant@ecole.fr',
        crypt('testtest', gen_salt('bf', 12)),
        'Thomas',
        'Bernard',
        'SUPERVISOR',
        false,
        true
    ),
    (
        'lea.moreau@ecole.fr',
        crypt('testtest', gen_salt('bf', 12)),
        'Léa',
        'Moreau',
        'STUDENT',
        false,
        true
    )
ON CONFLICT (email) DO NOTHING;
