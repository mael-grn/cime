import type { Metadata } from 'next';
import { getSchoolName } from '@/utils/env';
import { StudentServerService } from '@/services/server/StudentServerService';
import { StudentPhotoServerService } from '@/services/server/StudentPhotoServerService';
import { s3Storage } from '@/utils/s3Storage';
import { PhotosGalleryClient, type PhotoWithUrlDTO } from '@/components/photos/PhotosGalleryClient';
import type { StudentDTO } from '@/models/Student';

export async function generateMetadata(): Promise<Metadata> {
  const schoolName = getSchoolName();
  return {
    title: `Photos | ${schoolName}`,
  };
}

export default async function PhotosPage() {
  let initialStudents: StudentDTO[] = [];
  let initialPhotos: PhotoWithUrlDTO[] = [];

  try {
    const [students, photos] = await Promise.all([
      StudentServerService.getAll(),
      StudentPhotoServerService.getAll(),
    ]);

    initialStudents = students.map((s) => s.toDTO());

    // Génération des URLs pré-signées pour le rendu SSR
    initialPhotos = await Promise.all(
      photos.map(async (photo) => {
        let downloadUrl = '';
        try {
          downloadUrl = await s3Storage.getPresignedDownloadUrl(photo.s3Key, 900);
        } catch {
          downloadUrl = `/api/students/photos/${photo.id}`;
        }
        return {
          ...photo.toDTO(),
          downloadUrl,
        };
      })
    );
  } catch (error) {
    console.error('Erreur chargement SSR photos:', error);
  }

  return (
    <PhotosGalleryClient
      initialPhotos={initialPhotos}
      students={initialStudents}
    />
  );
}
