import { NextResponse } from 'next/server';
import { z } from 'zod';
import { SESSION_COOKIE_NAME, createSessionToken, SESSION_COOKIE_OPTIONS } from '@/utils/auth';
import { query } from '@/utils/db';
import { User } from '@/models/User';
import { verifyAdminAccess, verifyAuthSession } from '@/utils/serverAuth';

const updateProfileSchema = z.object({
  firstName: z.string().min(2, 'Le prénom doit comporter au moins 2 caractères'),
  lastName: z.string().min(2, 'Le nom doit comporter au moins 2 caractères'),
  email: z.string().email('Format d’adresse email invalide'),
});

interface UserDbRow {
  id: string;
  email: string;
  first_name: string;
  last_name: string;
  role: string;
  droits?: boolean;
  is_admin?: boolean;
  is_active: boolean;
  password_hash?: string;
  last_login_at: Date | string | null;
  created_at: Date | string;
  failed_attempts?: number;
  locked_until?: Date | string | null;
  role_label?: string;
}

export async function GET() {
  try {
    const authCheck = await verifyAuthSession();

    if (!authCheck.isAuthenticated || !authCheck.session) {
      return NextResponse.json(
        { success: false, error: authCheck.error || 'Non authentifié.' },
        { status: authCheck.status || 401 }
      );
    }

    const result = await query<UserDbRow>(
      'SELECT u.id, u.email, u.first_name, u.last_name, u.role, u.droits, u.is_active, u.last_login_at, u.created_at, r.label as role_label FROM users u LEFT JOIN roles r ON u.role = r.id WHERE u.id = $1 LIMIT 1',
      [authCheck.session.sub]
    );

    const userRow = result.rows[0];
    if (!userRow || !userRow.is_active) {
      return NextResponse.json({ success: false, error: 'Utilisateur introuvable ou inactif.' }, { status: 404 });
    }

    const user = User.fromRow(userRow);
    return NextResponse.json({ success: true, user: user.toDTO() }, { status: 200 });
  } catch (err) {
    console.error('Erreur GET /api/auth/profile:', err);
    return NextResponse.json({ success: false, error: 'Erreur interne du serveur.' }, { status: 500 });
  }
}

export async function PATCH(request: Request) {
  try {
    const authCheck = await verifyAdminAccess();

    // Contrôle d'autorisation strict : Seul un compte ayant le titre Administrateur peut modifier ses informations
    if (!authCheck.isAuthorized || !authCheck.session) {
      return NextResponse.json(
        {
          success: false,
          error: 'Accès refusé : seules les personnes disposant des droits Administrateur peuvent modifier ces informations.',
        },
        { status: authCheck.status || 403 }
      );
    }

    const rawBody: unknown = await request.json();
    const parseResult = updateProfileSchema.safeParse(rawBody);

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

    const { firstName, lastName, email } = parseResult.data;

    // Vérifier si l'adresse email est déjà prise par un autre compte
    const conflictResult = await query<{ id: string }>(
      'SELECT id FROM users WHERE LOWER(email) = LOWER($1) AND id != $2 LIMIT 1',
      [email, authCheck.session.sub]
    );

    if (conflictResult.rows.length > 0) {
      return NextResponse.json(
        {
          success: false,
          error: 'Cette adresse email est déjà utilisée par un autre compte.',
        },
        { status: 409 }
      );
    }

    // Récupérer l'utilisateur existant
    const currentResult = await query<UserDbRow>(
      'SELECT u.id, u.email, u.first_name, u.last_name, u.role, u.droits, u.is_active, u.last_login_at, u.created_at, r.label as role_label FROM users u LEFT JOIN roles r ON u.role = r.id WHERE u.id = $1 LIMIT 1',
      [authCheck.session.sub]
    );

    const currentUserRow = currentResult.rows[0];
    if (!currentUserRow || !currentUserRow.is_active) {
      return NextResponse.json({ success: false, error: 'Utilisateur introuvable ou inactif.' }, { status: 404 });
    }

    const user = User.fromRow(currentUserRow);
    const validation = user.updateProfile(firstName, lastName, email);

    if (!validation.isValid) {
      return NextResponse.json(
        {
          success: false,
          error: 'Validation du profil échouée',
          errors: validation.errors,
        },
        { status: 400 }
      );
    }

    // Mise à jour paramétrée en base de données
    await query(
      'UPDATE users SET first_name = $1, last_name = $2, email = $3, updated_at = NOW() WHERE id = $4',
      [user.firstName, user.lastName, user.email, user.id]
    );

    // Audit de sécurité
    const clientIp = request.headers.get('x-forwarded-for')?.split(',')[0]?.trim() || 'unknown';
    await query(
      'INSERT INTO audit_logs (user_id, action, details, ip_address) VALUES ($1, $2, $3, $4)',
      [
        user.id,
        'PROFILE_UPDATED',
        JSON.stringify({
          updatedFields: ['firstName', 'lastName', 'email'],
          newEmail: user.email,
        }),
        clientIp,
      ]
    );

    // Renouveler le token de session JWT
    const updatedToken = await createSessionToken({
      userId: user.id,
      email: user.email,
      role: user.role,
      droits: user.droits,
      isAdmin: user.isAdmin,
    });

    const response = NextResponse.json(
      {
        success: true,
        user: user.toDTO(),
      },
      { status: 200 }
    );

    response.cookies.set(SESSION_COOKIE_NAME, updatedToken, SESSION_COOKIE_OPTIONS);
    return response;
  } catch (err) {
    console.error('Erreur PATCH /api/auth/profile:', err);
    return NextResponse.json({ success: false, error: 'Erreur interne du serveur.' }, { status: 500 });
  }
}
