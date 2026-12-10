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

    const { id: photoId } = await params;
    const photo = await StudentPhotoServerService.getById(photoId);

    if (!photo) {
      return NextResponse.json(
        { success: false, error: 'Photo introuvable.' },
        { status: 404 }
      );
    }

    // Récupération du flux binaire directement depuis S3/MinIO
    // Permet à l'application de servir la photo sans exposer publiquement le stockage,
    // et préparera l'application pour le déchiffrement applicatif KMS.
    const { stream, contentType } = await s3Storage.getObjectStream(photo.s3Key);

    return new NextResponse(stream, {
      headers: {
        'Content-Type': contentType,
        'Cache-Control': 'private, no-cache, no-store, must-revalidate',
        'Content-Disposition': `inline; filename="${photo.originalName}"`,
      },
    });
  } catch (error: any) {
    console.error('Erreur GET /api/students/photos/[id]:', error);
    return NextResponse.json(
      { success: false, error: 'Erreur lors de la récupération du fichier.' },
      { status: 500 }
    );
  }
}

export async function DELETE(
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

    const { id: photoId } = await params;
    const deleted = await StudentPhotoServerService.deletePhoto(photoId);

    if (!deleted) {
      return NextResponse.json(
        { success: false, error: 'Photo introuvable.' },
        { status: 404 }
      );
    }

    return NextResponse.json({
      success: true,
      message: 'Photo supprimée avec succès.',
    });
  } catch (error: any) {
    console.error('Erreur DELETE /api/students/photos/[id]:', error);
    return NextResponse.json(
      { success: false, error: 'Erreur serveur lors de la suppression de la photo.' },
      { status: 500 }
    );
  }
}
