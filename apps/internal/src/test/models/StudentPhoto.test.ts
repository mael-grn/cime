import { describe, it, expect } from 'vitest';
import { StudentPhoto } from '@/models/StudentPhoto';

describe('StudentPhoto Model (POO)', () => {
  const validUUID = '123e4567-e89b-12d3-a456-426614174000';
  const student1 = '223e4567-e89b-12d3-a456-426614174001';
  const student2 = '323e4567-e89b-12d3-a456-426614174002';

  it('devrait instancier un objet StudentPhoto valide', () => {
    const photo = new StudentPhoto({
      s3Key: 'students/photos/test.jpg',
      s3Bucket: 'cime-storage',
      originalName: 'classe_cm2.jpg',
      mimeType: 'image/jpeg',
      sizeBytes: 1024 * 500, // 500 Ko
      uploadedBy: validUUID,
      studentIds: [student1, student2],
    });

    expect(photo.id).toBeDefined();
    expect(photo.s3Key).toBe('students/photos/test.jpg');
    expect(photo.originalName).toBe('classe_cm2.jpg');
    expect(photo.mimeType).toBe('image/jpeg');
    expect(photo.sizeBytes).toBe(512000);
    expect(photo.studentIds).toEqual([student1, student2]);
    expect(photo.isEncrypted).toBe(false);
    expect(photo.isAssociatedWithStudent(student1)).toBe(true);
    expect(photo.isAssociatedWithStudent('other-id')).toBe(false);
  });

  it('devrait rejeter un type MIME non autorisé', () => {
    expect(() => {
      new StudentPhoto({
        s3Key: 'students/photos/script.sh',
        s3Bucket: 'cime-storage',
        originalName: 'script.sh',
        mimeType: 'text/x-shellscript',
        sizeBytes: 100,
        uploadedBy: validUUID,
        studentIds: [student1],
      });
    }).toThrow(/Type MIME non autorisé/);
  });

  it('devrait rejeter un fichier dépassant la limite de taille', () => {
    expect(() => {
      new StudentPhoto({
        s3Key: 'students/photos/heavy.png',
        s3Bucket: 'cime-storage',
        originalName: 'heavy.png',
        mimeType: 'image/png',
        sizeBytes: 20 * 1024 * 1024, // 20 Mo > 15 Mo
        uploadedBy: validUUID,
        studentIds: [student1],
      });
    }).toThrow(/dépasse la taille maximale/);
  });

  it('devrait accepter une photo sans élève associé (0..n)', () => {
    const photo = new StudentPhoto({
      s3Key: 'students/photos/test.jpg',
      s3Bucket: 'cime-storage',
      originalName: 'test.jpg',
      mimeType: 'image/jpeg',
      sizeBytes: 1000,
      uploadedBy: validUUID,
      studentIds: [],
    });

    expect(photo.studentIds).toEqual([]);
    expect(photo.isAssociatedWithStudent('any-id')).toBe(false);
  });

  it('devrait sérialiser correctement en DTO', () => {
    const photo = new StudentPhoto({
      s3Key: 'students/photos/test.webp',
      s3Bucket: 'cime-storage',
      originalName: 'portrait.webp',
      mimeType: 'IMAGE/WEBP',
      sizeBytes: 25000,
      uploadedBy: validUUID,
      studentIds: [student1],
      kmsKeyId: 'arn:aws:kms:eu-west-3:123456789012:key/test-key',
      isEncrypted: true,
    });

    const dto = photo.toDTO();
    expect(dto.originalName).toBe('portrait.webp');
    expect(dto.mimeType).toBe('image/webp');
    expect(dto.isEncrypted).toBe(true);
    expect(dto.kmsKeyId).toBe('arn:aws:kms:eu-west-3:123456789012:key/test-key');
    expect(dto.studentIds).toEqual([student1]);
  });
});
