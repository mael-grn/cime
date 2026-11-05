export type ThemeMode = 'light' | 'dark' | 'system';

export const THEME_COOKIE_NAME = 'cime_theme';
export const THEME_STORAGE_KEY = 'cime-theme';

/**
 * Récupère le thème actif enregistré côté client (localStorage),
 * avec repli sur 'system' par défaut.
 */
export function getStoredTheme(): ThemeMode {
  if (typeof window === 'undefined') {
    return 'system';
  }
  try {
    const stored = localStorage.getItem(THEME_STORAGE_KEY);
    if (stored === 'light' || stored === 'dark' || stored === 'system') {
      return stored;
    }
  } catch {
    // Échec silencieux si stockage restreint
  }
  return 'system';
}

/**
 * Applique le thème au document HTML racine et synchronise
 * le stockage local et le cookie pour le rendu SSR sans clignotement.
 */
export function applyTheme(theme: ThemeMode): void {
  if (typeof document === 'undefined') {
    return;
  }

  if (theme === 'system') {
    document.documentElement.removeAttribute('data-theme');
  } else {
    document.documentElement.setAttribute('data-theme', theme);
  }

  try {
    localStorage.setItem(THEME_STORAGE_KEY, theme);
    document.cookie = `${THEME_COOKIE_NAME}=${theme}; path=/; max-age=31536000; SameSite=Lax`;
  } catch {
    // Échec silencieux
  }
}
