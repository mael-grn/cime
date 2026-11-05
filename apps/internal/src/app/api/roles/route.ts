import { NextResponse } from 'next/server';
import { cookies } from 'next/headers';
import { SESSION_COOKIE_NAME, verifySessionToken } from '@/utils/auth';
import { query } from '@/utils/db';

interface RoleDbRow {
  id: string;
  label: string;
  description: string | null;
}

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

    const result = await query<RoleDbRow>(
      'SELECT id, label, description FROM roles ORDER BY label ASC'
    );

    return NextResponse.json({
      success: true,
      roles: result.rows,
    });
  } catch (err) {
    console.error('Erreur GET /api/roles:', err);
    return NextResponse.json(
      { success: false, error: 'Erreur lors de la récupération des rôles.' },
      { status: 500 }
    );
  }
}
