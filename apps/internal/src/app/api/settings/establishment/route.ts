import { NextResponse } from 'next/server';
import { z } from 'zod';
import { query } from '@/utils/db';
import { getSchoolName } from '@/utils/env';
import { verifyAdminAccess, attachRefreshedToken } from '@/utils/serverAuth';

const updateEstablishmentSchema = z.object({
  name: z.string().min(2, "Le nom de l'établissement doit comporter au moins 2 caractères"),
});

export async function GET() {
  try {
    const authCheck = await verifyAdminAccess();
    if (!authCheck.isAuthorized) {
      return NextResponse.json(
        { success: false, error: authCheck.error || 'Accès refusé : privilèges administrateur requis.' },
        { status: authCheck.status || 403 }
      );
    }

    const result = await query<{ value: string }>(
      "SELECT value FROM establishment_settings WHERE key = 'name' LIMIT 1"
    );

    const name = result.rows[0]?.value || getSchoolName();

    const response = NextResponse.json({
      success: true,
      settings: {
        name,
      },
    });

    return attachRefreshedToken(response, authCheck.refreshedToken);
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
    const authCheck = await verifyAdminAccess();
    if (!authCheck.isAuthorized || !authCheck.session) {
      return NextResponse.json(
        { success: false, error: authCheck.error || 'Accès refusé : privilèges administrateur requis.' },
        { status: authCheck.status || 403 }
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
        authCheck.session.sub,
        'ESTABLISHMENT_NAME_UPDATED',
        JSON.stringify({ newName: name }),
        clientIp,
      ]
    );

    const response = NextResponse.json({
      success: true,
      settings: {
        name,
      },
    });

    return attachRefreshedToken(response, authCheck.refreshedToken);
  } catch (err) {
    console.error('Erreur PATCH /api/settings/establishment:', err);
    return NextResponse.json(
      { success: false, error: 'Erreur lors de la mise à jour des paramètres de l’établissement.' },
      { status: 500 }
    );
  }
}
