import { NextResponse } from "next/server";
import { cookies } from "next/headers";
import { SESSION_COOKIE_NAME, verifySessionToken } from "@/utils/auth";
import { query } from "@/utils/db";
import { User } from "@/models/User";

interface UserDbRow {
  id: string;
  email: string;
  first_name: string;
  last_name: string;
  role: string;
  is_admin: boolean;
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
      "SELECT u.id, u.email, u.first_name, u.last_name, u.role, u.is_admin, u.is_active, u.last_login_at, u.created_at, r.label as role_label FROM users u LEFT JOIN roles r ON u.role = r.id WHERE u.id = $1 LIMIT 1",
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

    return NextResponse.json(
      {
        success: true,
        user: user.toDTO(),
      },
      { status: 200 },
    );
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
