/**
 * Bibliothèque de formes morphables et palettes de tons selon DESIGN.md.
 */

export const FORMES = {
  cercle: { n: 0, a: 0 },
  cookie4: { n: 4, a: 0.09 },
  cookie7: { n: 7, a: 0.075 },
  cookie9: { n: 9, a: 0.06 },
  soleil: { n: 12, a: 0.1, rayon: true },
  fleur: { n: 8, a: 0.13, petale: true },
  trefle: { n: 4, a: 0.22, petale: true },
  pentagone: { n: 5, a: 0.09 },
  triangle: { n: 3, a: 0.13 },
} as const;

export type NomForme = keyof typeof FORMES;

/**
 * Liste des formes Material 3 Expressive définies dans DESIGN.md.
 */
export const FORMES_MATERIAL_3: NomForme[] = [
  'cookie4',
  'cookie7',
  'cookie9',
  'soleil',
  'fleur',
  'trefle',
  'pentagone',
  'triangle',
  'cercle',
];

/**
 * Retourne une forme aléatoire parmi les formes Material 3.
 * Peut exclure une forme donnée (ex: forme de repos pour le morphing de sortie).
 */
export function formeAleatoireMaterial3(exclure?: NomForme): NomForme {
  const selection = exclure
    ? FORMES_MATERIAL_3.filter((f) => f !== exclure)
    : FORMES_MATERIAL_3;
  const index = Math.floor(Math.random() * selection.length);
  return selection[index] ?? 'trefle';
}

export function forme(nom: NomForme): string {
  const cfg: { n: number; a: number; rayon?: boolean; petale?: boolean } = FORMES[nom];
  const N = 96;
  const pts: string[] = [];
  for (let i = 0; i < N; i++) {
    const t = (i / N) * Math.PI * 2 - Math.PI / 2;
    let f = 0;
    if (cfg.n) {
      const c = Math.cos(cfg.n * t);
      if (cfg.petale) f = 2 * Math.abs(Math.cos((cfg.n * t) / 2)) - 1;
      else if (cfg.rayon) f = 2 * Math.pow((c + 1) / 2, 3) - 1;
      else f = c;
    }
    const r = (47 * (1 + cfg.a * f)) / (1 + cfg.a);
    pts.push(`${(50 + r * Math.cos(t)).toFixed(2)} ${(50 + r * Math.sin(t)).toFixed(2)}`);
  }
  return `M${pts.join('L')}Z`;
}

/**
 * Cache des chemins de formes normalisés en pourcentages (0% à 100%)
 * pour être utilisés dans CSS clip-path: path("...") ou SVG ClipPathUnits.
 */
const CLIP_PATH_CACHE = new Map<NomForme, string>();

export function formeClipPath(nom: NomForme): string {
  if (CLIP_PATH_CACHE.has(nom)) {
    return CLIP_PATH_CACHE.get(nom)!;
  }
  const cfg: { n: number; a: number; rayon?: boolean; petale?: boolean } = FORMES[nom];
  const N = 96;
  const pts: string[] = [];
  for (let i = 0; i < N; i++) {
    const t = (i / N) * Math.PI * 2 - Math.PI / 2;
    let f = 0;
    if (cfg.n) {
      const c = Math.cos(cfg.n * t);
      if (cfg.petale) f = 2 * Math.abs(Math.cos((cfg.n * t) / 2)) - 1;
      else if (cfg.rayon) f = 2 * Math.pow((c + 1) / 2, 3) - 1;
      else f = c;
    }
    // r normalisé sur 100px (rayon max ~47px centré en 50,50)
    const r = (47 * (1 + cfg.a * f)) / (1 + cfg.a);
    const x = (50 + r * Math.cos(t)).toFixed(2);
    const y = (50 + r * Math.sin(t)).toFixed(2);
    pts.push(`${x}px ${y}px`);
  }
  const res = `polygon(${pts.join(', ')})`;
  CLIP_PATH_CACHE.set(nom, res);
  return res;
}

export const TONS = {
  accent: {
    fond: 'bg-accent',
    encre: 'text-sur-accent',
    remplissage: 'fill-accent',
    vif: 'fill-vif-accent',
  },
  lilas: {
    fond: 'bg-lilas',
    encre: 'text-sur-lilas',
    remplissage: 'fill-lilas',
    vif: 'fill-vif-lilas',
  },
  menthe: {
    fond: 'bg-menthe',
    encre: 'text-sur-menthe',
    remplissage: 'fill-menthe',
    vif: 'fill-vif-menthe',
  },
  peche: {
    fond: 'bg-peche',
    encre: 'text-sur-peche',
    remplissage: 'fill-peche',
    vif: 'fill-vif-peche',
  },
  citron: {
    fond: 'bg-citron',
    encre: 'text-sur-citron',
    remplissage: 'fill-citron',
    vif: 'fill-vif-citron',
  },
  ciel: {
    fond: 'bg-ciel',
    encre: 'text-sur-ciel',
    remplissage: 'fill-ciel',
    vif: 'fill-vif-ciel',
  },
  rose: {
    fond: 'bg-rose',
    encre: 'text-sur-rose',
    remplissage: 'fill-rose',
    vif: 'fill-vif-rose',
  },
} as const;

export type Ton = keyof typeof TONS;
