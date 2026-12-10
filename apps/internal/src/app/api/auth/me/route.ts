import { NextResponse } from "next/server";
import { cookies } from "next/headers";
import {
  SESSION_COOKIE_NAME,
  SESSION_COOKIE_OPTIONS,
  createSessionToken,
  verifySessionToken,
} from "@/utils/auth";
import { query } from "@/utils/db";
import { User } from "@/models/User";

interface UserDbRow {
  id: string;
  email: string;
  first_name: string;
  last_name: string;
  role: string;
  droits?: boolean;
  is_admin?: boolean;
  is_active: boolean;
  last_login_at: Date | null;
  created_at: Date;
  role_label?: string;
}

export async function GET() {
  try {
    const cookieStore = await cookies();
    const token = cookieStore.get(SESSION_COOKIE_NAME)?.value;

    if (!token) {
      return NextResponse.json(
        {
          success: false,
          error: "Non authentifié.",
        },
        { status: 401 },
      );
    }

    const payload = await verifySessionToken(token);
    if (!payload) {
      return NextResponse.json(
        {
          success: false,
          error: "Session expirée ou invalide.",
        },
        { status: 401 },
      );
    }

    const result = await query<UserDbRow>(
      "SELECT u.id, u.email, u.first_name, u.last_name, u.role, u.droits, u.is_active, u.last_login_at, u.created_at, r.label as role_label FROM users u LEFT JOIN roles r ON u.role = r.id WHERE u.id = $1 LIMIT 1",
      [payload.sub],
    );

    const userRow = result.rows[0];
    if (!userRow || !userRow.is_active) {
      return NextResponse.json(
        {
          success: false,
          error: "Utilisateur introuvable ou inactif.",
        },
        { status: 401 },
      );
    }

    const user = User.fromRow(userRow);

    const response = NextResponse.json(
      {
        success: true,
        user: user.toDTO(),
      },
      { status: 200 },
    );

    // Si les données de session JWT ne correspondent pas aux permissions réelles en DB
    // (ex: isAdmin mis à jour, rôle changé), on rafraîchit automatiquement le cookie !
    if (
      payload.isAdmin !== user.isAdmin ||
      payload.role !== user.role ||
      payload.email !== user.email
    ) {
      try {
        const refreshedToken = await createSessionToken({
          userId: user.id,
          email: user.email,
          role: user.role,
          isAdmin: user.isAdmin,
        });
        response.cookies.set(
          SESSION_COOKIE_NAME,
          refreshedToken,
          SESSION_COOKIE_OPTIONS,
        );
      } catch {
        // En cas d'erreur de signature, la réponse est tout de même transmise
      }
    }

    return response;
  } catch (err) {
    console.error("Erreur API Auth Me:", err);
    return NextResponse.json(
      {
        success: false,
        error: "Erreur interne lors de la vérification de session.",
      },
      { status: 500 },
    );
  }
}
