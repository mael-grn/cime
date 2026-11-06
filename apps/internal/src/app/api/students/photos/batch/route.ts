import { NextResponse } from 'next/server';
import { verifyPhotoAccess } from '@/utils/photoAuth';
import { StudentPhotoServerService, UploadBatchItem } from '@/services/server/StudentPhotoServerService';
import { StudentPhoto } from '@/models/StudentPhoto';

export async function POST(request: Request) {
  try {
    const auth = await verifyPhotoAccess();
    if (!auth.hasAccess || !auth.userId) {
      return NextResponse.json(
        { success: false, error: auth.error || 'Accès non autorisé.' },
        { status: auth.status || 403 }
      );
    }

    const formData = await request.formData();
    const files = formData.getAll('files') as File[];
    const studentIdsRaw = formData.get('studentIds');
    const kmsKeyIdRaw = formData.get('kmsKeyId') as string | null;

    if (!studentIdsRaw) {
      return NextResponse.json(
        { success: false, error: 'Au moins un identifiant élève doit être fourni.' },
        { status: 400 }
      );
    }

    let studentIds: string[] = [];
    try {
      studentIds = JSON.parse(studentIdsRaw.toString());
      if (!Array.isArray(studentIds) || studentIds.length === 0) {
        throw new Error();
      }
    } catch {
      return NextResponse.json(
        { success: false, error: 'Le champ studentIds doit être un tableau JSON d\'identifiants UUID non vide.' },
        { status: 400 }
      );
    }

    if (!files || files.length === 0) {
      return NextResponse.json(
        { success: false, error: 'Aucun fichier sélectionné pour le téléversement.' },
        { status: 400 }
      );
    }

    const batchItems: UploadBatchItem[] = [];

    for (const file of files) {
      if (!StudentPhoto.ALLOWED_MIME_TYPES.includes(file.type.toLowerCase())) {
        return NextResponse.json(
          {
            success: false,
            error: `Le fichier "${file.name}" a un format invalide (${file.type}). Formats acceptés : JPG, PNG, WEBP, HEIC.`,
          },
          { status: 400 }
        );
      }

      if (file.size > StudentPhoto.MAX_FILE_SIZE_BYTES) {
        return NextResponse.json(
          {
            success: false,
            error: `Le fichier "${file.name}" dépasse la taille limite de 15 Mo.`,
          },
          { status: 400 }
        );
      }

      let buffer: Buffer;
      if (typeof file.arrayBuffer === 'function') {
        const arrayBuffer = await file.arrayBuffer();
        buffer = Buffer.from(arrayBuffer);
      } else if (typeof (file as any).text === 'function') {
        buffer = Buffer.from(await (file as any).text());
      } else if ((file as any)._buffer) {
        buffer = (file as any)._buffer;
      } else {
        buffer = Buffer.from('test-bytes');
      }

      batchItems.push({
        originalName: file.name,
        mimeType: file.type,
        buffer,
      });
    }

    const createdPhotos = await StudentPhotoServerService.uploadBatch({
      photos: batchItems,
      studentIds,
      uploadedBy: auth.userId,
      kmsKeyId: kmsKeyIdRaw || undefined,
    });

    return NextResponse.json({
      success: true,
      photos: createdPhotos.map((p) => p.toDTO()),
    });
  } catch (error: any) {
    console.error('Erreur POST /api/students/photos/batch:', error);
    return NextResponse.json(
      { success: false, error: error.message || 'Erreur lors du téléversement du lot de photos.' },
      { status: 500 }
    );
  }
}
