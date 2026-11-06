import { NextResponse } from 'next/server';
import { z } from 'zod';
import { GuardianServerService } from '@/services/server/GuardianServerService';
import { verifyAuthSession, verifyAdminAccess } from '@/utils/serverAuth';

const updateGuardianSchema = z.object({
  firstName: z.string().min(1, 'Le prénom est obligatoire').optional(),
  lastName: z.string().min(1, 'Le nom est obligatoire').optional(),
  email: z.string().email('Format d’adresse email invalide').optional(),
  phone: z.string().nullable().optional(),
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

    const guardian = await GuardianServerService.getById(id);
    if (!guardian) {
      return NextResponse.json(
        { success: false, error: 'Responsable légal introuvable.' },
        { status: 404 }
      );
    }

    const students = await GuardianServerService.getStudentsForGuardian(id);

    return NextResponse.json({
      success: true,
      guardian: {
        ...guardian.toDTO(),
        students,
      },
    });
  } catch (error) {
    console.error('Erreur GET /api/guardians/[id]:', error);
    return NextResponse.json(
      { success: false, error: 'Erreur serveur lors de la récupération du responsable.' },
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
    const adminCheck = await verifyAdminAccess();
    if (!adminCheck.isAuthorized) {
      return NextResponse.json(
        {
          success: false,
          error: adminCheck.error || 'Accès interdit. Seuls les administrateurs peuvent modifier un responsable.',
        },
        { status: adminCheck.status || 403 }
      );
    }

    const body = await request.json();
    const parsed = updateGuardianSchema.safeParse(body);

    if (!parsed.success) {
      return NextResponse.json(
        { success: false, error: parsed.error.issues[0]?.message || 'Données invalides.' },
        { status: 400 }
      );
    }

    const existing = await GuardianServerService.getById(id);
    if (!existing) {
      return NextResponse.json(
        { success: false, error: 'Responsable légal introuvable.' },
        { status: 404 }
      );
    }

    // Vérification de collision d'email si l'email change
    if (parsed.data.email && parsed.data.email.toLowerCase() !== existing.email.toLowerCase()) {
      const emailTaken = await GuardianServerService.existsByEmail(parsed.data.email, id);
      if (emailTaken) {
        return NextResponse.json(
          { success: false, error: 'Un autre responsable légal utilise déjà cette adresse email.' },
          { status: 409 }
        );
      }
    }

    const updated = await GuardianServerService.update(id, parsed.data);
    const students = await GuardianServerService.getStudentsForGuardian(id);

    return NextResponse.json({
      success: true,
      guardian: {
        ...updated.toDTO(),
        students,
      },
    });
  } catch (error) {
    console.error('Erreur PATCH /api/guardians/[id]:', error);
    return NextResponse.json(
      { success: false, error: 'Erreur serveur lors de la modification du responsable.' },
      { status: 500 }
    );
  }
}
