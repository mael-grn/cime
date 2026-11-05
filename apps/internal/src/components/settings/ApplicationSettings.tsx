'use client';

import { useState, useEffect } from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import { Card } from '@/components/ui/Card';
import { Badge } from '@/components/ui/Badge';
import { getStoredTheme, applyTheme, type ThemeMode } from '@/utils/theme';
import { forme, type NomForme } from '@/utils/formes';
import { Sun, Moon, Laptop, Sparkles } from 'lucide-react';

interface ThemeOption {
  id: ThemeMode;
  label: string;
  icon: typeof Sun;
  forme: NomForme;
}

const THEME_OPTIONS: ThemeOption[] = [
  { id: 'light', label: 'Clair', icon: Sun, forme: 'soleil' },
  { id: 'dark', label: 'Sombre', icon: Moon, forme: 'cookie9' },
  { id: 'system', label: 'Système', icon: Laptop, forme: 'fleur' },
];

/**
 * Réglages de l'application :
 * - Sélecteur de mode sombre / clair / système avec transition d'arrière-plan glissant (layoutId).
 * - Prévisualisation dynamique des formes et des teintes pastel selon le thème actif.
 * - Préférence d'animation avec interrupteur à ressort physique Framer Motion.
 */
export function ApplicationSettings() {
  const [theme, setTheme] = useState<ThemeMode>('system');
  const [mounted, setMounted] = useState(false);
  const [animationsEnabled, setAnimationsEnabled] = useState(true);

  // Initialisation synchronisée avec localStorage
  useEffect(() => {
    setTheme(getStoredTheme());
    setMounted(true);
  }, []);

  const handleSelectTheme = (newTheme: ThemeMode) => {
    setTheme(newTheme);
    applyTheme(newTheme);
  };

  const currentOption = THEME_OPTIONS.find((opt) => opt.id === theme) || THEME_OPTIONS[2]!;

  return (
    <div className="w-full flex flex-col gap-6">
      {/* Réglage du thème / mode sombre */}
      <Card title="Thème">
        <div className="flex flex-col gap-6">
          {/* Sélecteur de thème avec glissement Framer Motion */}
          <div
            role="radiogroup"
            aria-label="Sélection du thème d'affichage"
            className="relative grid grid-cols-3 p-1.5 rounded-full bg-surface-2 border border-trait max-w-md"
          >
            {THEME_OPTIONS.map((opt) => {
              const isActive = mounted && theme === opt.id;
              const Icon = opt.icon;

              return (
                <motion.button
                  key={opt.id}
                  role="radio"
                  aria-checked={isActive}
                  onClick={() => handleSelectTheme(opt.id)}
                  whileHover={{ scale: 1.03 }}
                  whileTap={{ scale: 0.95 }}
                  transition={{ type: 'spring', stiffness: 500, damping: 28 }}
                  className={`relative z-10 flex items-center justify-center gap-2 h-11 text-bouton font-bold cursor-pointer outline-none focus-visible:ring-2 focus-visible:ring-primaire select-none ${
                    isActive ? 'text-sur-primaire' : 'text-encre-2 hover:text-encre'
                  }`}
                >
                  {/* Pastille glissante d'arrière-plan actif */}
                  {isActive && (
                    <motion.div
                      layoutId="themeActivePill"
                      initial={{ borderRadius: 24 }}
                      animate={{ borderRadius: 24 }}
                      whileHover={{ borderRadius: 16 }}
                      whileTap={{ borderRadius: 12 }}
                      transition={{ type: 'spring', stiffness: 450, damping: 30 }}
                      className="absolute inset-0 bg-primaire"
                    />
                  )}

                  <span className="relative z-10 flex items-center gap-2">
                    <Icon className="size-4 shrink-0" />
                    <span>{opt.label}</span>
                  </span>
                </motion.button>
              );
            })}
          </div>

          {/* Prévisualisation des palettes et formes du thème actif */}
          <div className="p-6 rounded-xl bg-surface-2 border border-trait flex flex-col sm:flex-row items-center justify-between gap-6">
            <div className="flex items-center gap-5">
              {/* Forme M3 animée avec rotation et morphing de transition */}
              <AnimatePresence mode="wait">
                <motion.div
                  key={theme}
                  initial={{ scale: 0.8, rotate: -20, opacity: 0 }}
                  animate={{ scale: 1, rotate: 0, opacity: 1 }}
                  exit={{ scale: 0.8, rotate: 20, opacity: 0 }}
                  transition={{ type: 'spring', stiffness: 400, damping: 22 }}
                  className="relative size-14 shrink-0 flex items-center justify-center"
                >
                  <svg
                    viewBox="0 0 100 100"
                    aria-hidden="true"
                    className="absolute inset-0 size-full fill-lilas"
                  >
                    <path d={forme(currentOption.forme)} />
                  </svg>
                  <Sparkles className="relative size-6 text-sur-lilas" />
                </motion.div>
              </AnimatePresence>

              <div className="flex flex-col gap-1">
                <span className="font-bold text-corps-l text-encre">
                  Mode {currentOption.label.toLowerCase()} actif
                </span>
                <span className="text-etiquette text-encre-2">
                  Variables de teintes pastel expressives et contrastes
                </span>
              </div>
            </div>

            {/* Échantillons de teintes du thème */}
            <div className="flex items-center gap-2 flex-wrap">
              <Badge label="Lilas" role="DIRECTOR" />
              <Badge label="Menthe" role="STUDENT" />
              <Badge label="Ciel" role="TEACHER" />
              <Badge label="Pêche" role="COOK" />
            </div>
          </div>
        </div>
      </Card>

      {/* Réglage des animations */}
      <Card title="Animations">
        <div className="flex items-center justify-between p-4 rounded-champ bg-surface-2 border border-trait">
          <div className="flex flex-col">
            <span className="font-bold text-corps-l text-encre">Animations de transition</span>
            <span className="text-etiquette text-encre-2">
              Transitions de courbure et ressorts Framer Motion
            </span>
          </div>

          {/* Interrupteur animé par ressort Framer Motion */}
          <motion.button
            type="button"
            role="switch"
            aria-checked={animationsEnabled}
            aria-label="Activer ou désactiver les animations"
            onClick={() => setAnimationsEnabled((prev) => !prev)}
            initial={{ borderRadius: 20 }}
            animate={{ borderRadius: 20 }}
            whileHover={{ scale: 1.05 }}
            whileTap={{ scale: 0.95 }}
            transition={{ type: 'spring', stiffness: 500, damping: 30 }}
            className={`relative w-14 h-8 p-1 cursor-pointer outline-none focus-visible:ring-2 focus-visible:ring-primaire ${
              animationsEnabled ? 'bg-primaire' : 'bg-surface ring-2 ring-inset ring-trait'
            }`}
          >
            <motion.div
              layout
              transition={{ type: 'spring', stiffness: 500, damping: 30 }}
              initial={{ borderRadius: 16 }}
              animate={{
                x: animationsEnabled ? 24 : 0,
                borderRadius: animationsEnabled ? 16 : 8,
              }}
              className={`size-6 ${
                animationsEnabled ? 'bg-sur-primaire' : 'bg-encre-2'
              }`}
            />
          </motion.button>
        </div>
      </Card>
    </div>
  );
}
