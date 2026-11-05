import type { NomForme } from '@/utils/formes';

export type ThemeMode = 'light' | 'dark' | 'system';
export type AccentColor = 'lilas' | 'menthe' | 'peche' | 'citron' | 'ciel' | 'rose';

export const THEME_COOKIE_NAME = 'cime_theme';
export const THEME_STORAGE_KEY = 'cime-theme';

export const ACCENT_COOKIE_NAME = 'cime_accent';
export const ACCENT_STORAGE_KEY = 'cime-accent';
export const DEFAULT_ACCENT: AccentColor = 'lilas';

export const ANIMATIONS_COOKIE_NAME = 'cime_animations';
export const ANIMATIONS_STORAGE_KEY = 'cime-animations';

export interface AccentColorOption {
  id: AccentColor;
  label: string;
  description: string;
  forme: NomForme;
  hoverForme: NomForme;
  tonFond: string;
  tonEncre: string;
  tonVif: string;
}

export const ACCENT_OPTIONS: AccentColorOption[] = [
  {
    id: 'lilas',
    label: 'Lilas',
    description: 'Identité & institution',
    forme: 'cookie9',
    hoverForme: 'soleil',
    tonFond: 'bg-lilas',
    tonEncre: 'text-sur-lilas',
    tonVif: 'fill-vif-lilas',
  },
  {
    id: 'menthe',
    label: 'Menthe',
    description: 'Succès & progression',
    forme: 'trefle',
    hoverForme: 'cookie7',
    tonFond: 'bg-menthe',
    tonEncre: 'text-sur-menthe',
    tonVif: 'fill-vif-menthe',
  },
  {
    id: 'peche',
    label: 'Pêche',
    description: 'Création & dynamisme',
    forme: 'cookie4',
    hoverForme: 'trefle',
    tonFond: 'bg-peche',
    tonEncre: 'text-sur-peche',
    tonVif: 'fill-vif-peche',
  },
  {
    id: 'citron',
    label: 'Citron',
    description: 'Énergie & clarté',
    forme: 'pentagone',
    hoverForme: 'fleur',
    tonFond: 'bg-citron',
    tonEncre: 'text-sur-citron',
    tonVif: 'fill-vif-citron',
  },
  {
    id: 'ciel',
    label: 'Ciel',
    description: 'Information & encours',
    forme: 'soleil',
    hoverForme: 'cookie9',
    tonFond: 'bg-ciel',
    tonEncre: 'text-sur-ciel',
    tonVif: 'fill-vif-ciel',
  },
  {
    id: 'rose',
    label: 'Rose',
    description: 'Audace & alerte',
    forme: 'fleur',
    hoverForme: 'cookie4',
    tonFond: 'bg-rose',
    tonEncre: 'text-sur-rose',
    tonVif: 'fill-vif-rose',
  },
];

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

/**
 * Récupère la couleur d'accent active côté client (localStorage),
 * avec repli sur 'lilas' par défaut.
 */
export function getStoredAccent(): AccentColor {
  if (typeof window === 'undefined') {
    return DEFAULT_ACCENT;
  }
  try {
    const stored = localStorage.getItem(ACCENT_STORAGE_KEY);
    if (
      stored === 'lilas' ||
      stored === 'menthe' ||
      stored === 'peche' ||
      stored === 'citron' ||
      stored === 'ciel' ||
      stored === 'rose'
    ) {
      return stored;
    }
  } catch {
    // Échec silencieux
  }
  return DEFAULT_ACCENT;
}

/**
 * Applique la couleur d'accent au document HTML racine et synchronise
 * le stockage local et le cookie pour la persistance et le SSR.
 */
export function applyAccent(accent: AccentColor): void {
  if (typeof document === 'undefined') {
    return;
  }

  document.documentElement.setAttribute('data-accent', accent);

  try {
    localStorage.setItem(ACCENT_STORAGE_KEY, accent);
    document.cookie = `${ACCENT_COOKIE_NAME}=${accent}; path=/; max-age=31536000; SameSite=Lax`;
  } catch {
    // Échec silencieux
  }
}

/**
 * Récupère la préférence d'activation des animations depuis le localStorage.
 * Activé (true) par défaut.
 */
export function getStoredAnimations(): boolean {
  if (typeof window === 'undefined') {
    return true;
  }
  try {
    const stored = localStorage.getItem(ANIMATIONS_STORAGE_KEY);
    if (stored !== null) {
      return stored !== 'false';
    }
  } catch {
    // Échec silencieux
  }
  return true;
}

/**
 * Applique la préférence d'animations sur le document racine,
 * dans le localStorage et les cookies, et émet un événement global.
 */
export function applyAnimations(enabled: boolean): void {
  if (typeof document === 'undefined') {
    return;
  }

  if (enabled) {
    document.documentElement.removeAttribute('data-reduced-motion');
  } else {
    document.documentElement.setAttribute('data-reduced-motion', 'true');
  }

  try {
    localStorage.setItem(ANIMATIONS_STORAGE_KEY, String(enabled));
    document.cookie = `${ANIMATIONS_COOKIE_NAME}=${enabled}; path=/; max-age=31536000; SameSite=Lax`;
  } catch {
    // Échec silencieux
  }

  if (typeof window !== 'undefined') {
    window.dispatchEvent(
      new CustomEvent('cime:animations-changed', { detail: enabled })
    );
  }
}
