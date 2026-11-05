import { NextResponse } from 'next/server';
import { z } from 'zod';
import { query } from '@/utils/db';
import { Guardian, type GuardianDbRow } from '@/models/Guardian';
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

    const result = await query<GuardianDbRow>(
      'SELECT id, first_name, last_name, email, phone, created_at, updated_at FROM guardians ORDER BY last_name ASC, first_name ASC'
    );

    const guardians = result.rows.map((row) => Guardian.fromRow(row).toDTO());

    return NextResponse.json({
      success: true,
      guardians,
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
    const cleanEmail = email.trim().toLowerCase();

    // Vérifier l'unicité de l'email
    const existing = await query<GuardianDbRow>(
      'SELECT id FROM guardians WHERE email = $1 LIMIT 1',
      [cleanEmail]
    );

    if (existing.rows.length > 0) {
      return NextResponse.json(
        { success: false, error: 'Un responsable légal avec cette adresse email existe déjà.' },
        { status: 409 }
      );
    }

    const insertResult = await query<GuardianDbRow>(
      `INSERT INTO guardians (first_name, last_name, email, phone)
       VALUES ($1, $2, $3, $4)
       RETURNING id, first_name, last_name, email, phone, created_at, updated_at`,
      [firstName.trim(), lastName.trim(), cleanEmail, phone ? phone.trim() : null]
    );

    const row = insertResult.rows[0];
    if (!row) {
      throw new Error('Échec de la création du responsable légal.');
    }

    const guardian = Guardian.fromRow(row);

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
