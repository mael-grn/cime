import { NextResponse } from 'next/server';
import { cookies } from 'next/headers';
import { z } from 'zod';
import bcrypt from 'bcryptjs';
import { SESSION_COOKIE_NAME, verifySessionToken } from '@/utils/auth';
import { query } from '@/utils/db';
import { User } from '@/models/User';

const updateUserSchema = z.object({
  firstName: z.string().min(2, 'Le prénom doit comporter au moins 2 caractères').optional(),
  lastName: z.string().min(2, 'Le nom doit comporter au moins 2 caractères').optional(),
  email: z.string().email('Format d’adresse email invalide').optional(),
  role: z.string().min(1, 'Le rôle métier est obligatoire').optional(),
  isAdmin: z.boolean().optional(),
  password: z.string().min(6, 'Le mot de passe doit comporter au moins 6 caractères').optional(),
});

interface UserDbRow {
  id: string;
  email: string;
  first_name: string;
  last_name: string;
  role: string;
  is_admin: boolean;
  is_active: boolean;
  password_hash?: string;
  last_login_at?: Date | string | null;
  created_at: Date | string;
  failed_attempts?: number;
  locked_until?: Date | string | null;
  role_label?: string;
}

export async function GET(
  _request: Request,
  { params }: { params: Promise<{ id: string }> }
) {
  try {
    const { id } = await params;
    const cookieStore = await cookies();
    const token = cookieStore.get(SESSION_COOKIE_NAME)?.value;

    if (!token) {
      return NextResponse.json({ success: false, error: 'Non authentifié.' }, { status: 401 });
    }

    const session = await verifySessionToken(token);
    if (!session) {
      return NextResponse.json({ success: false, error: 'Session invalide.' }, { status: 401 });
    }

    const result = await query<UserDbRow>(
      'SELECT u.id, u.email, u.first_name, u.last_name, u.role, u.is_admin, u.is_active, u.last_login_at, u.created_at, r.label as role_label FROM users u LEFT JOIN roles r ON u.role = r.id WHERE u.id = $1 LIMIT 1',
      [id]
    );

    const row = result.rows[0];
    if (!row) {
      return NextResponse.json({ success: false, error: 'Utilisateur introuvable.' }, { status: 404 });
    }

    const user = User.fromRow(row);
    return NextResponse.json({ success: true, data: user.toDTO() });
  } catch (err) {
    console.error('Erreur GET /api/users/[id]:', err);
    return NextResponse.json(
      { success: false, error: 'Erreur lors de la récupération du membre.' },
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
    const cookieStore = await cookies();
    const token = cookieStore.get(SESSION_COOKIE_NAME)?.value;

    if (!token) {
      return NextResponse.json({ success: false, error: 'Non authentifié.' }, { status: 401 });
    }

    const session = await verifySessionToken(token);
    if (!session || !session.isAdmin) {
      return NextResponse.json(
        { success: false, error: 'Accès refusé : privilèges administrateur requis.' },
        { status: 403 }
      );
    }

    const rawBody: unknown = await request.json();
    const parseResult = updateUserSchema.safeParse(rawBody);

    if (!parseResult.success) {
      const errors = parseResult.error.errors.map((e) => e.message);
      return NextResponse.json(
        {
          success: false,
          error: 'Validation échouée',
          errors,
        },
        { status: 400 }
      );
    }

    const { firstName, lastName, email, role, isAdmin, password } = parseResult.data;

    // Récupérer l'utilisateur existant
    const currentResult = await query<UserDbRow>(
      'SELECT u.id, u.email, u.first_name, u.last_name, u.role, u.is_admin, u.is_active, u.last_login_at, u.created_at, r.label as role_label FROM users u LEFT JOIN roles r ON u.role = r.id WHERE u.id = $1 LIMIT 1',
      [id]
    );

    const currentUserRow = currentResult.rows[0];
    if (!currentUserRow) {
      return NextResponse.json({ success: false, error: 'Utilisateur introuvable.' }, { status: 404 });
    }

    // Vérifier l'unicité de l'email si modifié
    if (email && email.toLowerCase() !== currentUserRow.email.toLowerCase()) {
      const emailConflict = await query<{ id: string }>(
        'SELECT id FROM users WHERE LOWER(email) = LOWER($1) AND id != $2 LIMIT 1',
        [email, id]
      );
      if (emailConflict.rows.length > 0) {
        return NextResponse.json(
          { success: false, error: 'Cette adresse email est déjà utilisée par un autre membre.' },
          { status: 409 }
        );
      }
    }

    // Vérifier l'existence du rôle si modifié
    if (role && role !== currentUserRow.role) {
      const roleExists = await query<{ id: string; label: string }>(
        'SELECT id, label FROM roles WHERE id = $1 LIMIT 1',
        [role]
      );
      if (roleExists.rows.length === 0) {
        return NextResponse.json(
          { success: false, error: `Le rôle métier (${role}) n'existe pas.` },
          { status: 400 }
        );
      }
    }

    // Préparation de la mise à jour
    const updatedFirstName = firstName !== undefined ? firstName.trim() : currentUserRow.first_name;
    const updatedLastName = lastName !== undefined ? lastName.trim() : currentUserRow.last_name;
    const updatedEmail = email !== undefined ? email.toLowerCase().trim() : currentUserRow.email;
    const updatedRole = role !== undefined ? role : currentUserRow.role;
    const updatedIsAdmin = isAdmin !== undefined ? isAdmin : currentUserRow.is_admin;

    // Hachage du mot de passe si réinitialisation demandée
    let newPasswordHash: string | undefined;
    if (password && password.trim().length > 0) {
      newPasswordHash = await bcrypt.hash(password.trim(), 12);
    }

    if (newPasswordHash) {
      await query(
        `UPDATE users 
         SET first_name = $1, last_name = $2, email = $3, role = $4, is_admin = $5, password_hash = $6, failed_attempts = 0, locked_until = NULL, updated_at = NOW() 
         WHERE id = $7`,
        [updatedFirstName, updatedLastName, updatedEmail, updatedRole, updatedIsAdmin, newPasswordHash, id]
      );
    } else {
      await query(
        `UPDATE users 
         SET first_name = $1, last_name = $2, email = $3, role = $4, is_admin = $5, updated_at = NOW() 
         WHERE id = $6`,
        [updatedFirstName, updatedLastName, updatedEmail, updatedRole, updatedIsAdmin, id]
      );
    }

    const updatedRowResult = await query<UserDbRow>(
      'SELECT u.id, u.email, u.first_name, u.last_name, u.role, u.is_admin, u.is_active, u.last_login_at, u.created_at, r.label as role_label FROM users u LEFT JOIN roles r ON u.role = r.id WHERE u.id = $1 LIMIT 1',
      [id]
    );

    const updatedRow = updatedRowResult.rows[0];
    if (!updatedRow) {
      throw new Error('Erreur après mise à jour');
    }

    const updatedUser = User.fromRow(updatedRow);

    // Audit de sécurité
    const clientIp = request.headers.get('x-forwarded-for')?.split(',')[0]?.trim() || 'unknown';
    await query(
      'INSERT INTO audit_logs (user_id, action, details, ip_address) VALUES ($1, $2, $3, $4)',
      [
        session.sub,
        'USER_UPDATED',
        JSON.stringify({
          targetUserId: id,
          updatedFields: {
            role: updatedRole,
            isAdmin: updatedIsAdmin,
            name: `${updatedFirstName} ${updatedLastName}`,
            passwordReset: Boolean(newPasswordHash),
          },
        }),
        clientIp,
      ]
    );

    return NextResponse.json({
      success: true,
      data: updatedUser.toDTO(),
    });
  } catch (err) {
    console.error('Erreur PATCH /api/users/[id]:', err);
    return NextResponse.json(
      { success: false, error: 'Erreur lors de la modification du membre.' },
      { status: 500 }
    );
  }
}
