import { NextResponse } from "next/server";
import { z } from "zod";
import { query } from "@/utils/db";
import { User } from "@/models/User";
import {
  createSessionToken,
  SESSION_COOKIE_NAME,
  SESSION_COOKIE_OPTIONS,
} from "@/utils/auth";

const loginSchema = z.object({
  email: z.string().email("Format d’adresse email invalide"),
  password: z.string().min(1, "Le mot de passe est obligatoire"),
});

interface UserDbRow {
  id: string;
  email: string;
  password_hash: string;
  first_name: string;
  last_name: string;
  role: string;
  droits?: boolean;
  is_admin?: boolean;
  is_active: boolean;
  failed_attempts: number;
  locked_until: Date | null;
  last_login_at: Date | null;
  created_at: Date;
  role_label?: string;
}

export async function POST(request: Request) {
  try {
    const rawBody: unknown = await request.json();
    const parseResult = loginSchema.safeParse(rawBody);

    if (!parseResult.success) {
      return NextResponse.json(
        {
          success: false,
          error: "Identifiants invalides.",
          errors: parseResult.error.errors.map((e) => e.message),
        },
        { status: 400 },
      );
    }

    const { email, password } = parseResult.data;
    const clientIp =
      request.headers.get("x-forwarded-for")?.split(",")[0]?.trim() ||
      "unknown";

    // Recherche de l'utilisateur par requête strictement paramétrée avec jointure sur les rôles
    const userResult = await query<UserDbRow>(
      "SELECT u.id, u.email, u.password_hash, u.first_name, u.last_name, u.role, u.droits, u.is_active, u.failed_attempts, u.locked_until, u.last_login_at, u.created_at, r.label as role_label FROM users u LEFT JOIN roles r ON u.role = r.id WHERE LOWER(u.email) = LOWER($1) LIMIT 1",
      [email],
    );

    const userRow = userResult.rows[0];
    if (!userRow) {
      // Sécurité : message générique pour ne pas divulguer l'existence ou non de l'email
      return NextResponse.json(
        {
          success: false,
          error: "Identifiants incorrects.",
        },
        { status: 401 },
      );
    }

    const user = User.fromRow(userRow);

    // Vérification du verrouillage anti-force brute
    if (user.isLocked()) {
      return NextResponse.json(
        {
          success: false,
          error:
            "Compte temporairement verrouillé suite à plusieurs échecs. Veuillez patienter.",
        },
        { status: 423 },
      );
    }

    // Vérification du statut actif
    if (!user.isActive) {
      return NextResponse.json(
        {
          success: false,
          error:
            "Compte suspendu ou inactif. Veuillez contacter l’administration.",
        },
        { status: 403 },
      );
    }

    // Vérification du mot de passe haché
    const isPasswordValid = await user.verifyPasswordAsync(password);

    if (!isPasswordValid) {
      // Incrément des tentatives infructueuses en base de données
      const newAttempts = user.failedAttempts + 1;
      const shouldLock = newAttempts >= 5;

      await query(
        "UPDATE users SET failed_attempts = $1, locked_until = CASE WHEN $2 = true THEN NOW() + INTERVAL '15 minutes' ELSE NULL END, updated_at = NOW() WHERE id = $3",
        [newAttempts, shouldLock, user.id],
      );

      // Audit de sécurité
      await query(
        "INSERT INTO audit_logs (user_id, action, details, ip_address) VALUES ($1, $2, $3, $4)",
        [
          user.id,
          "LOGIN_FAILURE",
          JSON.stringify({
            reason: "INVALID_CREDENTIALS",
            attempts: newAttempts,
          }),
          clientIp,
        ],
      );

      return NextResponse.json(
        {
          success: false,
          error: "Identifiants incorrects.",
        },
        { status: 401 },
      );
    }

    // Authentification réussie : réinitialisation des échecs et mise à jour de la dernière connexion
    user.recordLogin();

    await query(
      "UPDATE users SET failed_attempts = 0, locked_until = NULL, last_login_at = NOW(), updated_at = NOW() WHERE id = $1",
      [user.id],
    );

    // Journalisation d'audit de sécurité
    await query(
      "INSERT INTO audit_logs (user_id, action, details, ip_address) VALUES ($1, $2, $3, $4)",
      [
        user.id,
        "LOGIN_SUCCESS",
        JSON.stringify({ role: user.role, isAdmin: user.isAdmin }),
        clientIp,
      ],
    );

    // Génération du token JWT sécurisé
    const sessionToken = await createSessionToken({
      userId: user.id,
      email: user.email,
      role: user.role,
      droits: user.droits,
      isAdmin: user.isAdmin,
    });

    // Construction de la réponse avec cookie sécurisé httpOnly
    const response = NextResponse.json(
      {
        success: true,
        user: user.toDTO(),
      },
      { status: 200 },
    );

    response.cookies.set(
      SESSION_COOKIE_NAME,
      sessionToken,
      SESSION_COOKIE_OPTIONS,
    );

    return response;
  } catch (err) {
    console.error("Erreur API Login:", err);
    return NextResponse.json(
      {
        success: false,
        error: "Une erreur interne est survenue lors de la connexion.",
      },
      { status: 500 },
    );
  }
}
