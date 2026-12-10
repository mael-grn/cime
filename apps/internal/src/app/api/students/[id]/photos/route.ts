import { NextResponse } from 'next/server';
import { verifyPhotoAccess } from '@/utils/photoAuth';
import { StudentPhotoServerService } from '@/services/server/StudentPhotoServerService';
import { s3Storage } from '@/utils/s3Storage';

export async function GET(
  _request: Request,
  { params }: { params: Promise<{ id: string }> }
) {
  try {
    const auth = await verifyPhotoAccess();
    if (!auth.hasAccess) {
      return NextResponse.json(
        { success: false, error: auth.error || 'Accès non autorisé.' },
        { status: auth.status || 403 }
      );
    }

    const { id: studentId } = await params;
    if (!studentId) {
      return NextResponse.json(
        { success: false, error: "Identifiant d'élève manquant." },
        { status: 400 }
      );
    }

    const photos = await StudentPhotoServerService.getByStudentId(studentId);

    // Génération d'URLs pré-signées sécurisées et temporaires pour l'accès aux photos
    const photosWithUrls = await Promise.all(
      photos.map(async (photo) => {
        let downloadUrl = '';
        try {
          downloadUrl = await s3Storage.getPresignedDownloadUrl(photo.s3Key, 900); // 15 minutes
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
    console.error('Erreur GET /api/students/[id]/photos:', error);
    return NextResponse.json(
      { success: false, error: 'Erreur serveur lors de la récupération des photos de l’élève.' },
      { status: 500 }
    );
  }
}
