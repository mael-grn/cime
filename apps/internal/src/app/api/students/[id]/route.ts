import { NextResponse } from 'next/server';
import { z } from 'zod';
import { StudentServerService } from '@/services/server/StudentServerService';
import { verifyAuthSession, verifyAdminAccess, attachRefreshedToken } from '@/utils/serverAuth';

const updateStudentSchema = z.object({
  firstName: z.string().min(1, 'Le prénom est obligatoire').optional(),
  lastName: z.string().min(1, 'Le nom est obligatoire').optional(),
  birthDate: z.string().regex(/^\d{4}-\d{2}-\d{2}$/, 'Format de date invalide (YYYY-MM-DD)').optional(),
  guardians: z
    .array(
      z.object({
        guardianId: z.string().uuid('Identifiant de responsable invalide'),
        relationship: z.enum(['PERE', 'MERE', 'GRAND_PERE', 'GRAND_MERE', 'TUTEUR', 'AUTRE']),
        relationshipCustom: z.string().optional().nullable(),
      })
    )
    .min(1, 'Au moins un responsable légal est obligatoire')
    .optional(),
});

export async function GET(
  _request: Request,
  { params }: { params: Promise<{ id: string }> }
) {
  try {
    const { id } = await params;
    const auth = await verifyAuthSession();
    if (!auth.isAuthenticated) {
      return NextResponse.json(
        { success: false, error: auth.error || 'Non authentifié.' },
        { status: auth.status || 401 }
      );
    }

    const student = await StudentServerService.getById(id);
    if (!student) {
      return NextResponse.json(
        { success: false, error: 'Élève introuvable.' },
        { status: 404 }
      );
    }

    return NextResponse.json({
      success: true,
      student: student.toDTO(),
    });
  } catch (error) {
    console.error('Erreur GET /api/students/[id]:', error);
    return NextResponse.json(
      { success: false, error: 'Erreur serveur lors de la récupération de l’élève.' },
      { status: 500 }
    );
  }
}

export async function PATCH(
  request: Request,
  { params }: { params: Promise<{ id: string }> }
) {
  try {
    const { id } = await params;
    // Seuls les administrateurs ont l'autorisation de modifier un élève
    const auth = await verifyAdminAccess();
    if (!auth.isAuthorized) {
      return NextResponse.json(
        { success: false, error: auth.error || 'Accès refusé : privilèges administrateur requis.' },
        { status: auth.status || 403 }
      );
    }

    const body = await request.json();
    const parsed = updateStudentSchema.safeParse(body);

    if (!parsed.success) {
      return NextResponse.json(
        { success: false, error: parsed.error.issues[0]?.message || 'Données invalides.' },
        { status: 400 }
      );
    }

    const { firstName, lastName, birthDate, guardians } = parsed.data;

    if (birthDate) {
      const dateObj = new Date(birthDate);
      if (isNaN(dateObj.getTime()) || dateObj > new Date()) {
        return NextResponse.json(
          { success: false, error: 'La date de naissance ne peut pas être dans le futur.' },
          { status: 400 }
        );
      }
    }

    // Vérifier l'existence de l'élève via le service serveur
    const exists = await StudentServerService.exists(id);
    if (!exists) {
      return NextResponse.json(
        { success: false, error: 'Élève introuvable.' },
        { status: 404 }
      );
    }

    const updatedStudent = await StudentServerService.update(id, {
      firstName,
      lastName,
      birthDate,
      guardians: guardians
        ? guardians.map((g) => ({
            guardianId: g.guardianId,
            relationship: g.relationship,
            relationshipCustom: g.relationshipCustom ?? undefined,
          }))
        : undefined,
    });

    const response = NextResponse.json({
      success: true,
      student: updatedStudent.toDTO(),
    });
    return attachRefreshedToken(response, auth.refreshedToken);
  } catch (error) {
    console.error('Erreur PATCH /api/students/[id]:', error);
    return NextResponse.json(
      { success: false, error: 'Erreur serveur lors de la mise à jour de l’élève.' },
      { status: 500 }
    );
  }
}
