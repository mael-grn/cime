import { NextResponse } from 'next/server';
import { UserServerService } from '@/services/server/UserServerService';
import { verifyAuthSession } from '@/utils/serverAuth';

export async function GET() {
  try {
    const authCheck = await verifyAuthSession();

    if (!authCheck.isAuthenticated) {
      return NextResponse.json(
        { success: false, error: authCheck.error || 'Non authentifié.' },
        { status: authCheck.status || 401 }
      );
    }

    const roles = await UserServerService.getRoles();

    return NextResponse.json({
      success: true,
      roles,
    });
  } catch (err) {
    console.error('Erreur GET /api/roles:', err);
    return NextResponse.json(
      { success: false, error: 'Erreur lors de la récupération des rôles.' },
      { status: 500 }
    );
  }
}
