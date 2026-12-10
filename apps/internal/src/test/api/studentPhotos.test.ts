import { describe, it, expect, vi, beforeEach } from 'vitest';
import { POST as batchRoute } from '@/app/api/students/photos/batch/route';
import { GET as getStudentPhotosRoute } from '@/app/api/students/[id]/photos/route';
import * as photoAuth from '@/utils/photoAuth';
import { StudentPhotoServerService } from '@/services/server/StudentPhotoServerService';
import { s3Storage } from '@/utils/s3Storage';
import { StudentPhoto } from '@/models/StudentPhoto';

describe('Student Photos API Endpoints', () => {
  beforeEach(() => {
    vi.restoreAllMocks();
  });

  describe('POST /api/students/photos/batch', () => {
    it("devrait refuser l'accès si l'utilisateur n'est ni prof ni admin", async () => {
      vi.spyOn(photoAuth, 'verifyPhotoAccess').mockResolvedValue({
        hasAccess: false,
        error: 'Accès refusé',
        status: 403,
      });

      const request = new Request('http://localhost/api/students/photos/batch', {
        method: 'POST',
      });

      const response = await batchRoute(request);
      const json = await response.json();

      expect(response.status).toBe(403);
      expect(json.success).toBe(false);
    });

    it('devrait accepter un lot de photos et retourner les DTOs créés', async () => {
      vi.spyOn(photoAuth, 'verifyPhotoAccess').mockResolvedValue({
        hasAccess: true,
        userId: '11111111-1111-1111-1111-111111111111',
        role: 'TEACHER',
      });

      const mockPhoto = new StudentPhoto({
        id: '22222222-2222-2222-2222-222222222222',
        s3Key: 'students/photos/sample.jpg',
        s3Bucket: 'cime-storage',
        originalName: 'photo1.jpg',
        mimeType: 'image/jpeg',
        sizeBytes: 1024,
        uploadedBy: '11111111-1111-1111-1111-111111111111',
        studentIds: ['33333333-3333-3333-3333-333333333333'],
      });

      vi.spyOn(StudentPhotoServerService, 'uploadBatch').mockResolvedValue([mockPhoto]);

      const formData = new FormData();
      const fakeBlob = new Blob(['fake-image-bytes'], { type: 'image/jpeg' });
      formData.append('files', fakeBlob, 'photo1.jpg');
      formData.append('studentIds', JSON.stringify(['33333333-3333-3333-3333-333333333333']));

      const request = {
        formData: async () => formData,
      } as unknown as Request;

      const response = await batchRoute(request);
      const json = await response.json();

      expect(response.status).toBe(200);
      expect(json.success).toBe(true);
      expect(json.photos).toHaveLength(1);
      expect(json.photos[0].originalName).toBe('photo1.jpg');
    });
  });

  describe('GET /api/students/[id]/photos', () => {
    it('devrait retourner les photos d’un élève avec URLs pré-signées', async () => {
      vi.spyOn(photoAuth, 'verifyPhotoAccess').mockResolvedValue({
        hasAccess: true,
        userId: '11111111-1111-1111-1111-111111111111',
        role: 'ADMIN',
        isAdmin: true,
      });

      const mockPhoto = new StudentPhoto({
        id: '22222222-2222-2222-2222-222222222222',
        s3Key: 'students/photos/sample.jpg',
        s3Bucket: 'cime-storage',
        originalName: 'photo1.jpg',
        mimeType: 'image/jpeg',
        sizeBytes: 1024,
        uploadedBy: '11111111-1111-1111-1111-111111111111',
        studentIds: ['student-123'],
      });

      vi.spyOn(StudentPhotoServerService, 'getByStudentId').mockResolvedValue([mockPhoto]);
      vi.spyOn(s3Storage, 'getPresignedDownloadUrl').mockResolvedValue('https://s3.example.com/signed-url');

      const request = new Request('http://localhost/api/students/student-123/photos');
      const params = Promise.resolve({ id: 'student-123' });

      const response = await getStudentPhotosRoute(request, { params });
      const json = await response.json();

      expect(response.status).toBe(200);
      expect(json.success).toBe(true);
      expect(json.photos).toHaveLength(1);
      expect(json.photos[0].downloadUrl).toBe('https://s3.example.com/signed-url');
    });
  });
});
