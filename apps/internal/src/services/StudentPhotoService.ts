import { StudentPhotoDTO } from '@/models/StudentPhoto';

export interface UploadBatchResponse {
  success: boolean;
  photos: StudentPhotoDTO[];
  error?: string;
}

export interface StudentPhotosResponse {
  success: boolean;
  photos: (StudentPhotoDTO & { downloadUrl: string })[];
  error?: string;
}

/**
 * Service client pour la manipulation des photos d'élèves (POO).
 */
export class StudentPhotoService {
  /**
   * Récupère toutes les photos de la galerie (avec URLs sécurisées).
   */
  public async getAllPhotos(): Promise<(StudentPhotoDTO & { downloadUrl: string })[]> {
    const res = await fetch('/api/students/photos');
    const data = await res.json();
    if (!res.ok || !data.success) {
      throw new Error(data.error || 'Erreur lors de la récupération des photos.');
    }
    return data.photos;
  }

  /**
   * Récupère toutes les photos associées à un élève (avec URLs sécurisées).
   */
  public async getPhotosByStudent(studentId: string): Promise<(StudentPhotoDTO & { downloadUrl: string })[]> {
    const res = await fetch(`/api/students/${studentId}/photos`);
    const data = await res.json();
    if (!res.ok || !data.success) {
      throw new Error(data.error || 'Erreur lors de la récupération des photos.');
    }
    return data.photos;
  }

  /**
   * Upload un lot de photos et les associe optionnellement à des élèves (globalement ou par photo).
   */
  public async uploadBatch(
    files: File[],
    studentIds?: string[],
    photoMetadata?: Record<string, { studentIds?: string[] }>
  ): Promise<StudentPhotoDTO[]> {
    const formData = new FormData();
    for (const file of files) {
      formData.append('files', file);
    }
    if (studentIds && studentIds.length > 0) {
      formData.append('studentIds', JSON.stringify(studentIds));
    }
    if (photoMetadata) {
      formData.append('photoMetadata', JSON.stringify(photoMetadata));
    }

    const res = await fetch('/api/students/photos/batch', {
      method: 'POST',
      body: formData,
    });

    const data = await res.json();
    if (!res.ok || !data.success) {
      throw new Error(data.error || 'Erreur lors du téléversement du lot de photos.');
    }
    return data.photos;
  }

  /**
   * Supprime une photo par son identifiant.
   */
  public async deletePhoto(photoId: string): Promise<void> {
    const res = await fetch(`/api/students/photos/${photoId}`, {
      method: 'DELETE',
    });
    const data = await res.json();
    if (!res.ok || !data.success) {
      throw new Error(data.error || 'Erreur lors de la suppression de la photo.');
    }
  }
}

export const studentPhotoService = new StudentPhotoService();
