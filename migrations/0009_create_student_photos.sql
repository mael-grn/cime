-- Migration 0009: Gestion des photos d'élèves (stockage objet S3/MinIO)
-- Architecture Single-Tenant CIME : respect strict de la 3FN, aucune table ni colonne d'école.
-- Préparé pour l'intégration future du chiffrement KMS et du contrôle d'accès strict (RBAC).

-- 1. Table principale des photos
CREATE TABLE IF NOT EXISTS student_photos (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    s3_key VARCHAR(512) NOT NULL UNIQUE,
    s3_bucket VARCHAR(128) NOT NULL,
    original_name VARCHAR(255) NOT NULL,
    mime_type VARCHAR(100) NOT NULL,
    size_bytes BIGINT NOT NULL,
    uploaded_by UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
    kms_key_id VARCHAR(255),
    is_encrypted BOOLEAN NOT NULL DEFAULT false,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_student_photos_uploaded_by ON student_photos(uploaded_by);
CREATE INDEX IF NOT EXISTS idx_student_photos_created_at ON student_photos(created_at);

-- 2. Table de liaison N-N (3FN) entre photos et élèves
-- Permet d'associer une même photo à plusieurs élèves (ex: photo de groupe, fratrie, projet)
CREATE TABLE IF NOT EXISTS student_photo_associations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    photo_id UUID NOT NULL REFERENCES student_photos(id) ON DELETE CASCADE,
    student_id UUID NOT NULL REFERENCES students(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_student_photo UNIQUE (photo_id, student_id)
);

CREATE INDEX IF NOT EXISTS idx_photo_assoc_student_id ON student_photo_associations(student_id);
CREATE INDEX IF NOT EXISTS idx_photo_assoc_photo_id ON student_photo_associations(photo_id);
