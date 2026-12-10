/**
 * Utilitaires de gestion des variables d'environnement.
 * Règle White-Label : Le nom de l'école ne doit JAMAIS être codé en dur.
 */

export function getSchoolName(): string {
  const name = process.env.NEXT_PUBLIC_SCHOOL_NAME || process.env.SCHOOL_NAME;
  if (!name || name.trim().length === 0) {
    throw new Error(
      'Configuration manquante : la variable d’environnement NEXT_PUBLIC_SCHOOL_NAME ou SCHOOL_NAME doit être définie.'
    );
  }
  return name.trim();
}

export function getSchoolTagline(): string {
  return process.env.NEXT_PUBLIC_SCHOOL_TAGLINE?.trim() || "L'excellence au service de votre avenir";
}

export function getSchoolContactEmail(): string {
  return process.env.NEXT_PUBLIC_SCHOOL_CONTACT_EMAIL?.trim() || 'contact@ecole.fr';
}

export function getInternalAppUrl(): string {
  return process.env.NEXT_PUBLIC_INTERNAL_URL?.trim() || 'http://localhost:3001';
}
