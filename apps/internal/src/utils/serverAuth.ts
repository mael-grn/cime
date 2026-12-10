import { cookies } from 'next/headers';
import { NextResponse } from 'next/server';
import { query } from '@/utils/db';
import {
  SESSION_COOKIE_NAME,
  SESSION_COOKIE_OPTIONS,
  createSessionToken,
  verifySessionToken,
  type SessionPayload,
} from '@/utils/auth';

export interface AdminAuthResult {
  isAuthorized: boolean;
  isAdmin: boolean;
  session?: SessionPayload;
  error?: string;
  status?: number;
  refreshedToken?: string;
}

export interface AuthSessionResult {
  isAuthenticated: boolean;
  session?: SessionPayload;
  error?: string;
  status?: number;
}

/**
 * Attache un token rafraîchi aux cookies de la réponse HTTP si disponible.
 */
export function attachRefreshedToken(
  response: NextResponse,
  refreshedToken?: string
): NextResponse {
  if (refreshedToken) {
    response.cookies.set(SESSION_COOKIE_NAME, refreshedToken, SESSION_COOKIE_OPTIONS);
  }
  return response;
}

/**
 * Résout et valide l'authentification d'un utilisateur sans exiger les droits administrateur.
 */
export async function verifyAuthSession(): Promise<AuthSessionResult> {
  try {
    const cookieStore = await cookies();
    const token = cookieStore.get(SESSION_COOKIE_NAME)?.value;

    if (!token) {
      return { isAuthenticated: false, error: 'Non authentifié.', status: 401 };
    }

    const session = await verifySessionToken(token);
    if (!session) {
      return { isAuthenticated: false, error: 'Session invalide ou expirée.', status: 401 };
    }

    return { isAuthenticated: true, session };
  } catch (err) {
    console.error('Erreur verifyAuthSession:', err);
    return { isAuthenticated: false, error: 'Erreur lors de la validation de la session.', status: 500 };
  }
}

/**
 * Résout et valide les droits d'administration de manière globale, résiliente et sécurisée.
 * 
 * 1. Vérifie le token de session JWT.
 * 2. Si le token contient déjà `isAdmin = true`, l'accès est validé immédiatement.
 * 3. Si le token contient `isAdmin = false` ou si le statut n'est pas encore synchronisé
 *    (ex: token stale, promotion récente en DB, session créée avant migration),
 *    interroge la base de données PostgreSQL en direct (source unique de vérité).
 * 4. Si la base de données confirme que le compte est administrateur (`is_admin = true` ou `role = 'ADMIN'`)
 *    et actif, l'autorisation est accordée ET un nouveau token est généré pour
 *    mettre à jour et pérenniser le cookie de session du navigateur.
 */
export async function verifyAdminAccess(): Promise<AdminAuthResult> {
  try {
    const cookieStore = await cookies();
    const token = cookieStore.get(SESSION_COOKIE_NAME)?.value;

    if (!token) {
      return {
        isAuthorized: false,
        isAdmin: false,
        error: 'Non authentifié.',
        status: 401,
      };
    }

    const session = await verifySessionToken(token);
    if (!session) {
      return {
        isAuthorized: false,
        isAdmin: false,
        error: 'Session invalide ou expirée.',
        status: 401,
      };
    }

    // Si le token indique déjà isAdmin = true, on autorise
    if (session.isAdmin) {
      return {
        isAuthorized: true,
        isAdmin: true,
        session,
      };
    }

    // Réconciliation globale avec la base de données PostgreSQL (source de vérité)
    if (session.sub) {
      try {
        const result = await query<{ droits?: boolean; is_admin?: boolean; role: string; is_active: boolean }>(
          'SELECT droits, role, is_active FROM users WHERE id = $1 LIMIT 1',
          [session.sub]
        );

        const dbUser = result?.rows?.[0];
        const isUserAdmin = dbUser?.droits === true || dbUser?.is_admin === true || dbUser?.role === 'ADMIN';
        if (dbUser && dbUser.is_active && isUserAdmin) {
          let refreshedToken: string | undefined;
          try {
            refreshedToken = await createSessionToken({
              userId: session.sub,
              email: session.email,
              role: dbUser.role || session.role,
              droits: true,
              isAdmin: true,
            });
          } catch {
            // Ignorer si la signature automatique échoue
          }

          return {
            isAuthorized: true,
            isAdmin: true,
            session: {
              ...session,
              isAdmin: true,
              role: dbUser.role || session.role,
            },
            refreshedToken,
          };
        }
      } catch (dbErr) {
        // En cas de mock dans les tests ou d'erreur de lecture DB
        console.warn('Vérification DB admin en fallback ignorée ou échouée:', dbErr);
      }
    }

    return {
      isAuthorized: false,
      isAdmin: false,
      session,
      error: 'Accès refusé : privilèges administrateur requis.',
      status: 403,
    };
  } catch (err) {
    console.error('Erreur verifyAdminAccess:', err);
    return {
      isAuthorized: false,
      isAdmin: false,
      error: 'Erreur interne lors de la vérification des privilèges.',
      status: 500,
    };
  }
}
