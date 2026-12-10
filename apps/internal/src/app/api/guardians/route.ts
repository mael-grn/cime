import { NextResponse } from 'next/server';
import { z } from 'zod';
import { GuardianServerService } from '@/services/server/GuardianServerService';
import { verifyAuthSession } from '@/utils/serverAuth';

const createGuardianSchema = z.object({
  firstName: z.string().min(1, 'Le prénom est obligatoire'),
  lastName: z.string().min(1, 'Le nom est obligatoire'),
  email: z.string().email('Format d’adresse email invalide'),
  phone: z.string().optional().nullable(),
});

export async function GET() {
  try {
    const auth = await verifyAuthSession();
    if (!auth.isAuthenticated) {
      return NextResponse.json(
        { success: false, error: auth.error || 'Non authentifié.' },
        { status: auth.status || 401 }
      );
    }

    const guardians = await GuardianServerService.getAll();

    return NextResponse.json({
      success: true,
      guardians: guardians.map((g) => g.toDTO()),
    });
  } catch (error) {
    console.error('Erreur GET /api/guardians:', error);
    return NextResponse.json(
      { success: false, error: 'Erreur serveur lors de la récupération des responsables légaux.' },
      { status: 500 }
    );
  }
}

export async function POST(request: Request) {
  try {
    const auth = await verifyAuthSession();
    if (!auth.isAuthenticated) {
      return NextResponse.json(
        { success: false, error: auth.error || 'Non authentifié.' },
        { status: auth.status || 401 }
      );
    }

    const body = await request.json();
    const parsed = createGuardianSchema.safeParse(body);

    if (!parsed.success) {
      return NextResponse.json(
        { success: false, error: parsed.error.issues[0]?.message || 'Données invalides.' },
        { status: 400 }
      );
    }

    const { firstName, lastName, email, phone } = parsed.data;

    // Vérifier l'unicité de l'email
    const exists = await GuardianServerService.existsByEmail(email);
    if (exists) {
      return NextResponse.json(
        { success: false, error: 'Un responsable légal avec cette adresse email existe déjà.' },
        { status: 409 }
      );
    }

    const guardian = await GuardianServerService.create({
      firstName,
      lastName,
      email,
      phone,
    });

    return NextResponse.json(
      {
        success: true,
        guardian: guardian.toDTO(),
      },
      { status: 201 }
    );
  } catch (error) {
    console.error('Erreur POST /api/guardians:', error);
    return NextResponse.json(
      { success: false, error: 'Erreur serveur lors de l’enregistrement du responsable légal.' },
      { status: 500 }
    );
  }
}
