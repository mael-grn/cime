/**
 * Utilitaires de variables d'environnement pour l'ERP / Intranet CIME.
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

export function getMarketingUrl(): string {
  return process.env.NEXT_PUBLIC_MARKETING_URL?.trim() || 'http://localhost:3000';
}
