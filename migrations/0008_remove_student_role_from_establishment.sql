-- Migration 0008: Suppression du rôle STUDENT pour les membres de l'établissement
-- Les élèves disposent de leur propre entité et table dédiée (students).
-- Les utilisateurs de l'établissement avec le rôle STUDENT sont migrés vers STAFF.

-- 1. Réassignation des éventuels utilisateurs ayant le rôle STUDENT vers STAFF
UPDATE users SET role = 'STAFF' WHERE role = 'STUDENT';

-- 2. Suppression du rôle STUDENT de la table des rôles
DELETE FROM roles WHERE id = 'STUDENT';
