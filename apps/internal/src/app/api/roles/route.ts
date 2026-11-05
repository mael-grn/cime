import { NextResponse } from 'next/server';
import { query } from '@/utils/db';
import { verifyAuthSession } from '@/utils/serverAuth';

interface RoleDbRow {
  id: string;
  label: string;
  description: string | null;
}

export async function GET() {
  try {
    const authCheck = await verifyAuthSession();

    if (!authCheck.isAuthenticated) {
      return NextResponse.json(
        { success: false, error: authCheck.error || 'Non authentifié.' },
        { status: authCheck.status || 401 }
      );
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
