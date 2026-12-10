import { verifyAuthSession } from '@/utils/serverAuth';

export interface PhotoAccessCheckResult {
  hasAccess: boolean;
  userId?: string;
  role?: string;
  isAdmin?: boolean;
  error?: string;
  status?: number;
}

/**
 * Vérifie si l'utilisateur actuel (prof ou admin) a l'autorisation d'accéder
 * ou d'uploader des photos d'élèves.
 * Conçu pour intégrer facilement les règles spécifiques futures (ex: assignation de classe).
 */
export async function verifyPhotoAccess(): Promise<PhotoAccessCheckResult> {
  const auth = await verifyAuthSession();
  if (!auth.isAuthenticated || !auth.session) {
    return {
      hasAccess: false,
      error: 'Non authentifié. Veuillez vous connecter.',
      status: 401,
    };
  }

  const { sub: userId, role, isAdmin, droits } = auth.session;

  const isUserAdmin = isAdmin === true || droits === true || role === 'ADMIN';
  const isTeacher = role === 'TEACHER' || role === 'ENSEIGNANT' || role === 'DIRECTOR';

  // Actuellement : autorisé aux profs, directeurs et administrateurs
  if (isUserAdmin || isTeacher) {
    return {
      hasAccess: true,
      userId,
      role,
      isAdmin: isUserAdmin,
    };
  }

  return {
    hasAccess: false,
    error: "Accès refusé : vous n'avez pas l'autorisation d'accéder aux photos des élèves.",
    status: 403,
  };
}
