import { query } from '@/utils/db';
import { StudentPhoto } from '@/models/StudentPhoto';
import { s3Storage } from '@/utils/s3Storage';

export interface UploadBatchItem {
  originalName: string;
  mimeType: string;
  buffer: Buffer;
  studentIds?: string[];
}

export interface UploadBatchOptions {
  photos: UploadBatchItem[];
  studentIds?: string[];
  uploadedBy: string;
  kmsKeyId?: string;
}

/**
 * Service serveur pour la persistance et la gestion des photos d'élèves.
 * Coordonne le stockage PostgreSQL (métadonnées & associations 3FN)
 * et le stockage objet MinIO/S3.
 */
export class StudentPhotoServerService {
  /**
   * Récupère une photo par son identifiant avec tous les IDs d'élèves associés.
   */
  public static async getById(id: string): Promise<StudentPhoto | null> {
    const photoRes = await query<{
      id: string;
      s3_key: string;
      s3_bucket: string;
      original_name: string;
      mime_type: string;
      size_bytes: string | number;
      uploaded_by: string;
      kms_key_id: string | null;
      is_encrypted: boolean;
      created_at: Date;
      updated_at: Date;
    }>(
      `SELECT id, s3_key, s3_bucket, original_name, mime_type, size_bytes, uploaded_by, kms_key_id, is_encrypted, created_at, updated_at
       FROM student_photos
       WHERE id = $1`,
      [id]
    );

    if (!photoRes.rows || photoRes.rows.length === 0 || !photoRes.rows[0]) {
      return null;
    }

    const row = photoRes.rows[0];

    const assocRes = await query<{ student_id: string }>(
      `SELECT student_id FROM student_photo_associations WHERE photo_id = $1`,
      [id]
    );

    const studentIds = assocRes.rows.map((r) => r.student_id);

    return new StudentPhoto({
      id: row.id,
      s3Key: row.s3_key,
      s3Bucket: row.s3_bucket,
      originalName: row.original_name,
      mimeType: row.mime_type,
      sizeBytes: Number(row.size_bytes),
      uploadedBy: row.uploaded_by,
      kmsKeyId: row.kms_key_id,
      isEncrypted: row.is_encrypted,
      studentIds,
      createdAt: new Date(row.created_at),
      updatedAt: new Date(row.updated_at),
    });
  }

  /**
   * Récupère toutes les photos (galerie complète) avec leurs associations d'élèves.
   */
  public static async getAll(): Promise<StudentPhoto[]> {
    const res = await query<{
      id: string;
      s3_key: string;
      s3_bucket: string;
      original_name: string;
      mime_type: string;
      size_bytes: string | number;
      uploaded_by: string;
      kms_key_id: string | null;
      is_encrypted: boolean;
      created_at: Date;
      updated_at: Date;
    }>(
      `SELECT id, s3_key, s3_bucket, original_name, mime_type, size_bytes, uploaded_by, kms_key_id, is_encrypted, created_at, updated_at
       FROM student_photos
       ORDER BY created_at DESC`
    );

    if (!res.rows || res.rows.length === 0) {
      return [];
    }

    const photoIds = res.rows.map((r) => r.id);
    const assocRes = await query<{ photo_id: string; student_id: string }>(
      `SELECT photo_id, student_id FROM student_photo_associations WHERE photo_id = ANY($1::uuid[])`,
      [photoIds]
    );

    const assocMap = new Map<string, string[]>();
    for (const a of assocRes.rows) {
      const current = assocMap.get(a.photo_id) || [];
      current.push(a.student_id);
      assocMap.set(a.photo_id, current);
    }

    return res.rows.map(
      (row) =>
        new StudentPhoto({
          id: row.id,
          s3Key: row.s3_key,
          s3Bucket: row.s3_bucket,
          originalName: row.original_name,
          mimeType: row.mime_type,
          sizeBytes: Number(row.size_bytes),
          uploadedBy: row.uploaded_by,
          kmsKeyId: row.kms_key_id,
          isEncrypted: row.is_encrypted,
          studentIds: assocMap.get(row.id) || [],
          createdAt: new Date(row.created_at),
          updatedAt: new Date(row.updated_at),
        })
    );
  }

  /**
   * Récupère toutes les photos associées à un élève spécifique.
   */
  public static async getByStudentId(studentId: string): Promise<StudentPhoto[]> {
    const res = await query<{
      id: string;
      s3_key: string;
      s3_bucket: string;
      original_name: string;
      mime_type: string;
      size_bytes: string | number;
      uploaded_by: string;
      kms_key_id: string | null;
      is_encrypted: boolean;
      created_at: Date;
      updated_at: Date;
    }>(
      `SELECT p.id, p.s3_key, p.s3_bucket, p.original_name, p.mime_type, p.size_bytes, p.uploaded_by, p.kms_key_id, p.is_encrypted, p.created_at, p.updated_at
       FROM student_photos p
       INNER JOIN student_photo_associations a ON p.id = a.photo_id
       WHERE a.student_id = $1
       ORDER BY p.created_at DESC`,
      [studentId]
    );

    if (!res.rows || res.rows.length === 0) {
      return [];
    }

    const photoIds = res.rows.map((r) => r.id);
    const assocRes = await query<{ photo_id: string; student_id: string }>(
      `SELECT photo_id, student_id FROM student_photo_associations WHERE photo_id = ANY($1::uuid[])`,
      [photoIds]
    );

    const assocMap = new Map<string, string[]>();
    for (const a of assocRes.rows) {
      const current = assocMap.get(a.photo_id) || [];
      current.push(a.student_id);
      assocMap.set(a.photo_id, current);
    }

    return res.rows.map(
      (row) =>
        new StudentPhoto({
          id: row.id,
          s3Key: row.s3_key,
          s3Bucket: row.s3_bucket,
          originalName: row.original_name,
          mimeType: row.mime_type,
          sizeBytes: Number(row.size_bytes),
          uploadedBy: row.uploaded_by,
          kmsKeyId: row.kms_key_id,
          isEncrypted: row.is_encrypted,
          studentIds: assocMap.get(row.id) || [studentId],
          createdAt: new Date(row.created_at),
          updatedAt: new Date(row.updated_at),
        })
    );
  }

  /**
   * Upload par lot (batch) de photos et les associe à un ou plusieurs élèves.
   * Optimisé pour la performance :
   * - Exécution concurrente contrôlée (pool de 5 uploads S3 simultanés) pour ne pas bloquer le thread Node.
   * - Batch insert SQL pour insérer toutes les métadonnées et associations en une seule passe.
   */
  public static async uploadBatch(options: UploadBatchOptions): Promise<StudentPhoto[]> {
    const { photos, studentIds, uploadedBy, kmsKeyId } = options;

    if (!photos || photos.length === 0) {
      throw new Error('Aucun fichier fourni pour le téléversement.');
    }

    // Récupération de tous les identifiants d'élèves uniques impliqués
    const allStudentIds = new Set<string>(studentIds || []);
    for (const p of photos) {
      if (p.studentIds) {
        for (const sid of p.studentIds) {
          allStudentIds.add(sid);
        }
      }
    }
    const uniqueStudentIds = Array.from(allStudentIds);

    // Vérifier l'existence des élèves en base s'il y en a
    if (uniqueStudentIds.length > 0) {
      const studentCheck = await query<{ count: string }>(
        `SELECT COUNT(*)::text as count FROM students WHERE id = ANY($1::uuid[])`,
        [uniqueStudentIds]
      );
      if (Number(studentCheck.rows[0]?.count || 0) !== uniqueStudentIds.length) {
        throw new Error("Un ou plusieurs élèves spécifiés n'existent pas.");
      }
    }

    const createdPhotos: StudentPhoto[] = [];
    const uploadedS3Keys: string[] = [];

    try {
      // 1. Préparation des instances StudentPhoto
      for (const item of photos) {
        const photoId = crypto.randomUUID();
        const extension = item.originalName.split('.').pop() || 'jpg';
        const s3Key = `students/photos/${photoId}.${extension}`;
        const photoStudentIds = item.studentIds !== undefined ? item.studentIds : (studentIds || []);

        const photoInstance = new StudentPhoto({
          id: photoId,
          s3Key,
          s3Bucket: s3Storage.getBucketName(),
          originalName: item.originalName,
          mimeType: item.mimeType,
          sizeBytes: item.buffer.length,
          uploadedBy,
          studentIds: photoStudentIds,
          kmsKeyId: kmsKeyId || null,
          isEncrypted: Boolean(kmsKeyId),
        });

        createdPhotos.push(photoInstance);
      }

      // 2. Uploads S3 / MinIO en concurrence contrôlée (concurrency pool = 5)
      const CONCURRENCY_LIMIT = 5;
      for (let i = 0; i < photos.length; i += CONCURRENCY_LIMIT) {
        const slice = photos.slice(i, i + CONCURRENCY_LIMIT);
        await Promise.all(
          slice.map(async (item, sliceIdx) => {
            const photoInstance = createdPhotos[i + sliceIdx]!;
            await s3Storage.uploadBuffer({
              key: photoInstance.s3Key,
              buffer: item.buffer,
              mimeType: item.mimeType,
              kmsKeyId,
            });
            uploadedS3Keys.push(photoInstance.s3Key);
          })
        );
      }

      // 3. Batch insert SQL des photos en une seule requête
      const photoValues: unknown[] = [];
      const photoPlaceholders: string[] = [];
      createdPhotos.forEach((p, idx) => {
        const offset = idx * 11;
        photoPlaceholders.push(
          `($${offset + 1}, $${offset + 2}, $${offset + 3}, $${offset + 4}, $${offset + 5}, $${offset + 6}, $${offset + 7}, $${offset + 8}, $${offset + 9}, $${offset + 10}, $${offset + 11})`
        );
        photoValues.push(
          p.id,
          p.s3Key,
          p.s3Bucket,
          p.originalName,
          p.mimeType,
          p.sizeBytes,
          p.uploadedBy,
          p.kmsKeyId,
          p.isEncrypted,
          p.createdAt,
          p.updatedAt
        );
      });

      await query(
        `INSERT INTO student_photos (id, s3_key, s3_bucket, original_name, mime_type, size_bytes, uploaded_by, kms_key_id, is_encrypted, created_at, updated_at)
         VALUES ${photoPlaceholders.join(', ')}`,
        photoValues
      );

      // 4. Batch insert SQL des associations (student_photo_associations)
      const assocValues: unknown[] = [];
      const assocPlaceholders: string[] = [];
      let assocCount = 0;

      for (const p of createdPhotos) {
        for (const sId of p.studentIds) {
          const offset = assocCount * 2;
          assocPlaceholders.push(`($${offset + 1}, $${offset + 2})`);
          assocValues.push(p.id, sId);
          assocCount++;
        }
      }

      if (assocPlaceholders.length > 0) {
        await query(
          `INSERT INTO student_photo_associations (photo_id, student_id)
           VALUES ${assocPlaceholders.join(', ')}
           ON CONFLICT (photo_id, student_id) DO NOTHING`,
          assocValues
        );
      }

      return createdPhotos;
    } catch (err) {
      // Nettoyage en cas d'échec
      await Promise.all(
        uploadedS3Keys.map(async (key) => {
          try {
            await s3Storage.deleteObject(key);
          } catch {
            // ignore cleanup errors
          }
        })
      );
      throw err;
    }
  }

  /**
   * Supprime une photo (du stockage S3 et de la base).
   */
  public static async deletePhoto(photoId: string): Promise<boolean> {
    const photo = await this.getById(photoId);
    if (!photo) {
      return false;
    }

    // Suppression S3
    try {
      await s3Storage.deleteObject(photo.s3Key);
    } catch (err) {
      console.warn(`Avertissement suppression S3 pour la clé ${photo.s3Key}:`, err);
    }

    // Suppression DB en cascade (student_photo_associations est supprimé via ON DELETE CASCADE)
    await query(`DELETE FROM student_photos WHERE id = $1`, [photoId]);
    return true;
  }
}
