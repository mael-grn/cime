'use client';

import { useState, useEffect } from 'react';
import { motion } from 'framer-motion';
import { Card } from '@/components/ui/Card';
import {
  getStoredTheme,
  applyTheme,
  getStoredAccent,
  applyAccent,
  ACCENT_OPTIONS,
  type ThemeMode,
  type AccentColor,
} from '@/utils/theme';
import { forme, type NomForme } from '@/utils/formes';
import { useAnimationConfig } from '@/components/animations/AnimationProvider';
import { notify } from '@/components/ui/NotificationToast';
import { Sun, Moon, Laptop, Check } from 'lucide-react';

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
 * Classes Tailwind spécifiques pour chaque tuile d'accent
 * afin de garantir que chaque couleur est compilée et appliquée.
 */
const ACCENT_TILE_THEMES: Record<
  AccentColor,
  {
    bgActive: string;
    textActive: string;
    fillVif: string;
  }
> = {
  lilas: {
    bgActive: 'bg-lilas',
    textActive: 'text-sur-lilas',
    fillVif: 'fill-vif-lilas',
  },
  menthe: {
    bgActive: 'bg-menthe',
    textActive: 'text-sur-menthe',
    fillVif: 'fill-vif-menthe',
  },
  peche: {
    bgActive: 'bg-peche',
    textActive: 'text-sur-peche',
    fillVif: 'fill-vif-peche',
  },
  citron: {
    bgActive: 'bg-citron',
    textActive: 'text-sur-citron',
    fillVif: 'fill-vif-citron',
  },
  ciel: {
    bgActive: 'bg-ciel',
    textActive: 'text-sur-ciel',
    fillVif: 'fill-vif-ciel',
  },
  rose: {
    bgActive: 'bg-rose',
    textActive: 'text-sur-rose',
    fillVif: 'fill-vif-rose',
  },
};

/**
 * Réglages de l'application :
 * - Sélecteur de mode sombre / clair / système avec transition d'arrière-plan glissant (layoutId).
 * - Sélecteur de couleur d'accent Material Expressive parmi les 6 familles du thème.
 * - Préférence d'animation avec interrupteur à ressort physique Framer Motion.
 */
export function ApplicationSettings() {
  const [theme, setTheme] = useState<ThemeMode>('system');
  const [accent, setAccent] = useState<AccentColor>('lilas');
  const [hoveredAccent, setHoveredAccent] = useState<AccentColor | null>(null);
  const [mounted, setMounted] = useState(false);
  const { animationsEnabled, toggleAnimations } = useAnimationConfig();

  // Initialisation synchronisée avec localStorage
  useEffect(() => {
    setTheme(getStoredTheme());
    setAccent(getStoredAccent());
    setMounted(true);
  }, []);

  const handleSelectTheme = (newTheme: ThemeMode) => {
    setTheme(newTheme);
    applyTheme(newTheme);
  };

  const handleSelectAccent = (newAccent: AccentColor) => {
    setAccent(newAccent);
    applyAccent(newAccent);
  };

  const handleToggleAnimations = () => {
    toggleAnimations();
    if (animationsEnabled) {
      notify.info('Animations de transition désactivées');
    } else {
      notify.success('Animations de transition activées');
    }
  };

  return (
    <div className="w-full flex flex-col gap-6">
      {/* Réglage du thème et couleur d'accent */}
      <Card title="Thème">
        <div className="flex flex-col gap-8">
          {/* 1. Mode d'affichage */}
          <div className="flex flex-col gap-3">
            <span className="font-bold text-corps-l text-encre">Mode d'affichage</span>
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
          </div>

          {/* 2. Sélection de la couleur d'accent Material Expressive */}
          <div className="flex flex-col gap-3">
            <div className="flex flex-col">
              <span className="font-bold text-corps-l text-encre">Couleur d'accent</span>
              <span className="text-etiquette text-encre-2">
                Sélectionnez la teinte dominante et les reflets interactifs parmi la palette officielle
              </span>
            </div>

            <div
              role="radiogroup"
              aria-label="Sélection de la couleur d'accent"
              className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-6 gap-3 pt-1"
            >
              {ACCENT_OPTIONS.map((opt) => {
                const isSelected = mounted && accent === opt.id;
                const isHovered = hoveredAccent === opt.id;
                const tileTheme = ACCENT_TILE_THEMES[opt.id];

                return (
                  <motion.button
                    key={opt.id}
                    type="button"
                    role="radio"
                    aria-checked={isSelected}
                    aria-label={`Couleur d'accent ${opt.label}`}
                    onClick={() => handleSelectAccent(opt.id)}
                    onMouseEnter={() => setHoveredAccent(opt.id)}
                    onMouseLeave={() => setHoveredAccent(null)}
                    initial={{ borderRadius: 24 }}
                    animate={{
                      borderRadius: isSelected ? 20 : 26,
                    }}
                    whileHover={{ scale: 1.05, borderRadius: 16 }}
                    whileTap={{ scale: 0.94, borderRadius: 12 }}
                    transition={{ type: 'spring', stiffness: 450, damping: 25 }}
                    className={`relative p-4 flex flex-col items-center gap-3 cursor-pointer outline-none focus-visible:ring-2 focus-visible:ring-primaire ${
                      isSelected
                        ? `${tileTheme.bgActive} ${tileTheme.textActive}`
                        : 'bg-surface-2 text-encre hover:bg-surface'
                    }`}
                  >
                    {/* Forme Material Expressive morphable avec la couleur du thème */}
                    <div className="relative size-12 shrink-0 flex items-center justify-center">
                      <svg
                        viewBox="0 0 100 100"
                        className="absolute inset-0 size-full pointer-events-none"
                        aria-hidden="true"
                      >
                        <motion.path
                          d={forme(opt.forme)}
                          animate={{
                            d: isHovered || isSelected ? forme(opt.hoverForme) : forme(opt.forme),
                            rotate: isHovered ? 45 : 0,
                            scale: isSelected ? 1.08 : 1,
                          }}
                          transition={{ type: 'spring', stiffness: 380, damping: 22 }}
                          className={tileTheme.fillVif}
                        />
                      </svg>

                      {/* Indicateur de sélection (coche animée) */}
                      {isSelected ? (
                        <motion.div
                          initial={{ scale: 0, opacity: 0, rotate: -30 }}
                          animate={{ scale: 1, opacity: 1, rotate: 0 }}
                          transition={{ type: 'spring', stiffness: 500, damping: 25 }}
                          className="relative z-10 size-5 flex items-center justify-center text-sur-primaire"
                        >
                          <Check className="size-4 stroke-[3]" />
                        </motion.div>
                      ) : (
                        <div className="relative z-10 size-2.5 rounded-full bg-surface" />
                      )}
                    </div>

                    {/* Libellé seul sans sous-titre */}
                    <span className="font-titre text-corps font-extrabold select-none">
                      {opt.label}
                    </span>
                  </motion.button>
                );
              })}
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
            onClick={handleToggleAnimations}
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
