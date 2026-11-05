import { NextResponse } from 'next/server';
import { cookies } from 'next/headers';
import { z } from 'zod';
import { SESSION_COOKIE_NAME, verifySessionToken } from '@/utils/auth';
import { query } from '@/utils/db';
import { getSchoolName } from '@/utils/env';

const updateEstablishmentSchema = z.object({
  name: z.string().min(2, "Le nom de l'établissement doit comporter au moins 2 caractères"),
});

export async function GET() {
  try {
    const cookieStore = await cookies();
    const token = cookieStore.get(SESSION_COOKIE_NAME)?.value;

    if (!token) {
      return NextResponse.json({ success: false, error: 'Non authentifié.' }, { status: 401 });
    }

    const session = await verifySessionToken(token);
    if (!session) {
      return NextResponse.json({ success: false, error: 'Session invalide.' }, { status: 401 });
    }

    if (!session.isAdmin) {
      return NextResponse.json(
        { success: false, error: 'Accès refusé : privilèges administrateur requis.' },
        { status: 403 }
      );
    }

    const result = await query<{ value: string }>(
      "SELECT value FROM establishment_settings WHERE key = 'name' LIMIT 1"
    );

    const name = result.rows[0]?.value || getSchoolName();

    return NextResponse.json({
      success: true,
      settings: {
        name,
      },
    });
  } catch (err) {
    console.error('Erreur GET /api/settings/establishment:', err);
    return NextResponse.json(
      { success: false, error: 'Erreur lors de la récupération des paramètres de l’établissement.' },
      { status: 500 }
    );
  }
}

export async function PATCH(request: Request) {
  try {
    const cookieStore = await cookies();
    const token = cookieStore.get(SESSION_COOKIE_NAME)?.value;

    if (!token) {
      return NextResponse.json({ success: false, error: 'Non authentifié.' }, { status: 401 });
    }

    const session = await verifySessionToken(token);
    if (!session) {
      return NextResponse.json({ success: false, error: 'Session invalide.' }, { status: 401 });
    }

    // Seul un administrateur peut modifier les paramètres de l'établissement
    if (!session.isAdmin) {
      return NextResponse.json(
        { success: false, error: 'Accès refusé : privilèges administrateur requis.' },
        { status: 403 }
      );
    }

    const rawBody: unknown = await request.json();
    const parseResult = updateEstablishmentSchema.safeParse(rawBody);

    if (!parseResult.success) {
      return NextResponse.json(
        {
          success: false,
          error: 'Validation échouée',
          errors: parseResult.error.errors.map((e) => e.message),
        },
        { status: 400 }
      );
    }

    const { name } = parseResult.data;

    // Mise à jour ou insertion dans establishment_settings (3FN & Single-tenant)
    await query(
      `INSERT INTO establishment_settings (key, value, updated_at) 
       VALUES ('name', $1, NOW()) 
       ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value, updated_at = NOW()`,
      [name]
    );

    // Audit de sécurité
    const clientIp = request.headers.get('x-forwarded-for')?.split(',')[0]?.trim() || 'unknown';
    await query(
      'INSERT INTO audit_logs (user_id, action, details, ip_address) VALUES ($1, $2, $3, $4)',
      [
        session.sub,
        'ESTABLISHMENT_NAME_UPDATED',
        JSON.stringify({ newName: name }),
        clientIp,
      ]
    );

    return NextResponse.json({
      success: true,
      settings: {
        name,
      },
    });
  } catch (err) {
    console.error('Erreur PATCH /api/settings/establishment:', err);
    return NextResponse.json(
      { success: false, error: 'Erreur lors de la mise à jour des paramètres de l’établissement.' },
      { status: 500 }
    );
  }
}
