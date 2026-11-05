import { NextResponse } from 'next/server';
import { z } from 'zod';
import bcrypt from 'bcryptjs';
import { query } from '@/utils/db';
import { User } from '@/models/User';
import { verifyAdminAccess, attachRefreshedToken } from '@/utils/serverAuth';

const createUserSchema = z.object({
  email: z.string().email('Format d’adresse email invalide'),
  firstName: z.string().min(2, 'Le prénom doit contenir au moins 2 caractères'),
  lastName: z.string().min(2, 'Le nom doit contenir au moins 2 caractères'),
  role: z.string().min(1, 'Le rôle est obligatoire'),
  droits: z.boolean().optional(),
  isAdmin: z.boolean().default(false),
  password: z.string().min(6, 'Le mot de passe doit comporter au moins 6 caractères').optional(),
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
  last_login_at?: Date | string | null;
  created_at: Date | string;
  failed_attempts?: number;
  locked_until?: Date | string | null;
  role_label?: string;
}

export async function GET() {
  try {
    const authCheck = await verifyAdminAccess();
    if (!authCheck.isAuthorized) {
      return NextResponse.json(
        { success: false, error: authCheck.error || 'Accès refusé : privilèges administrateur requis.' },
        { status: authCheck.status || 403 }
      );
    }

    const result = await query<UserDbRow>(
      'SELECT u.id, u.email, u.first_name, u.last_name, u.role, u.droits, u.is_active, u.last_login_at, u.created_at, r.label as role_label FROM users u LEFT JOIN roles r ON u.role = r.id ORDER BY u.created_at ASC'
    );

    const users = result.rows.map((row) => User.fromRow(row).toDTO());

    const response = NextResponse.json({
      success: true,
      data: users,
    });

    return attachRefreshedToken(response, authCheck.refreshedToken);
  } catch (err) {
    console.error('Erreur GET /api/users:', err);
    return NextResponse.json(
      { success: false, error: 'Erreur lors de la récupération des utilisateurs.' },
      { status: 500 }
    );
  }
}

export async function POST(request: Request) {
  try {
    const authCheck = await verifyAdminAccess();
    if (!authCheck.isAuthorized || !authCheck.session) {
      return NextResponse.json(
        { success: false, error: authCheck.error || 'Accès réservé aux administrateurs.' },
        { status: authCheck.status || 403 }
      );
    }

    const rawBody: unknown = await request.json();
    const parseResult = createUserSchema.safeParse(rawBody);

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

    const { email, firstName, lastName, role, droits, isAdmin, password } = parseResult.data;
    const userDroits = droits !== undefined ? droits : (isAdmin || false);

    // Vérification d'unicité de l'email
    const existing = await query<{ id: string }>(
      'SELECT id FROM users WHERE LOWER(email) = LOWER($1) LIMIT 1',
      [email]
    );

    if (existing.rows.length > 0) {
      return NextResponse.json(
        {
          success: false,
          error: 'Un utilisateur avec cette adresse email existe déjà.',
        },
        { status: 409 }
      );
    }

    // Vérifier l'existence du rôle
    const roleExists = await query<{ id: string; label: string }>(
      'SELECT id, label FROM roles WHERE id = $1 LIMIT 1',
      [role]
    );

    if (roleExists.rows.length === 0) {
      return NextResponse.json(
        {
          success: false,
          error: `Le rôle métier spécifié (${role}) n'existe pas.`,
        },
        { status: 400 }
      );
    }

    const roleLabel = roleExists.rows[0]?.label;

    // Mot de passe initial (haché par bcrypt cost 12)
    const initialPassword = password || 'testtest';
    const passwordHash = await bcrypt.hash(initialPassword, 12);

    const insertResult = await query<UserDbRow>(
      `INSERT INTO users (email, password_hash, first_name, last_name, role, droits, is_active)
       VALUES ($1, $2, $3, $4, $5, $6, true)
       RETURNING id, email, first_name, last_name, role, droits, is_active, last_login_at, created_at`,
      [email.toLowerCase().trim(), passwordHash, firstName.trim(), lastName.trim(), role, userDroits]
    );

    const createdRow = insertResult.rows[0];
    if (!createdRow) {
      throw new Error("Échec de l'insertion utilisateur");
    }

    createdRow.role_label = roleLabel;
    const user = User.fromRow(createdRow);

    // Audit de sécurité
    const clientIp = request.headers.get('x-forwarded-for')?.split(',')[0]?.trim() || 'unknown';
    await query(
      'INSERT INTO audit_logs (user_id, action, details, ip_address) VALUES ($1, $2, $3, $4)',
      [
        authCheck.session.sub,
        'USER_CREATED',
        JSON.stringify({ createdUserId: user.id, email: user.email, role: user.role, isAdmin: user.isAdmin }),
        clientIp,
      ]
    );

    const response = NextResponse.json(
      {
        success: true,
        data: user.toDTO(),
      },
      { status: 201 }
    );

    return attachRefreshedToken(response, authCheck.refreshedToken);
  } catch (err) {
    console.error('Erreur POST /api/users:', err);
    return NextResponse.json(
      {
        success: false,
        error: 'Erreur lors de la création de l’utilisateur.',
      },
      { status: 500 }
    );
  }
}
