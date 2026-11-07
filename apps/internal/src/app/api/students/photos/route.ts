import { NextResponse } from 'next/server';
import { verifyPhotoAccess } from '@/utils/photoAuth';
import { StudentPhotoServerService } from '@/services/server/StudentPhotoServerService';
import { s3Storage } from '@/utils/s3Storage';

export async function GET() {
  try {
    const auth = await verifyPhotoAccess();
    if (!auth.hasAccess) {
      return NextResponse.json(
        { success: false, error: auth.error || 'Accès non autorisé.' },
        { status: auth.status || 403 }
      );
    }

    const photos = await StudentPhotoServerService.getAll();

    // Génération des URLs pré-signées sécurisées
    const photosWithUrls = await Promise.all(
      photos.map(async (photo) => {
        let downloadUrl = '';
        try {
          downloadUrl = await s3Storage.getPresignedDownloadUrl(photo.s3Key, 900);
        } catch (err) {
          console.warn(`Impossible de générer l'URL signée pour ${photo.s3Key}:`, err);
        }
        return {
          ...photo.toDTO(),
          downloadUrl,
        };
      })
    );

    return NextResponse.json({
      success: true,
      photos: photosWithUrls,
    });
  } catch (error: any) {
    console.error('Erreur GET /api/students/photos:', error);
    return NextResponse.json(
      { success: false, error: 'Erreur serveur lors de la récupération de la galerie de photos.' },
      { status: 500 }
    );
  }
}
