'use client';

import { motion } from 'framer-motion';
import { MorphingForme } from '@/components/animations/MorphingForme';
import type { NomForme } from '@/utils/formes';

export interface ExpressiveLoaderProps {
  size?: 'sm' | 'md' | 'lg' | 'xl';
  formeDepart?: NomForme;
  className?: string;
  fillClassName?: string;
}

const SIZE_MAP = {
  sm: 'size-6',
  md: 'size-10',
  lg: 'size-16',
  xl: 'size-24',
};

/**
 * Loader global réutilisable Material 3 Expressive selon DESIGN.md.
 * Anime une forme morphable continue (cookie7 -> soleil -> fleur -> trefle -> cookie4)
 * avec rotation douce et animation d'entrée/sortie Framer Motion.
 */
export function ExpressiveLoader({
  size = 'md',
  formeDepart = 'cookie7',
  className = '',
  fillClassName = 'fill-primaire',
}: ExpressiveLoaderProps) {
  const sizeClass = SIZE_MAP[size] || SIZE_MAP.md;

  return (
    <motion.div
      initial={{ opacity: 0, scale: 0.5 }}
      animate={{ opacity: 1, scale: 1 }}
      exit={{ opacity: 0, scale: 0.5 }}
      transition={{ type: 'spring', stiffness: 450, damping: 25 }}
      className={`flex items-center justify-center ${className}`}
    >
      <MorphingForme
        nom={formeDepart}
        suite={['soleil', 'fleur', 'trefle', 'cookie4']}
        tourne
        dureeTourne={2.5}
        dureeMorph={1.8}
        className={`${sizeClass} ${fillClassName}`}
      />
    </motion.div>
  );
}
