'use client';

import type { ReactNode } from 'react';
import { motion } from 'framer-motion';

export interface PageTransitionProps {
  children: ReactNode;
  className?: string;
}

/**
 * Composant de transition globale pour l'apparition des pages et sous-pages.
 * Anime l'arrivée en fondu depuis la droite (x: 24 -> 0, opacity: 0 -> 1)
 * via un ressort fluide Framer Motion respectueux des règles M3 Expressive.
 */
export function PageTransition({ children, className = 'w-full' }: PageTransitionProps) {
  return (
    <motion.div
      initial={{ opacity: 0, x: 28 }}
      animate={{ opacity: 1, x: 0 }}
      transition={{
        type: 'spring',
        stiffness: 320,
        damping: 30,
        mass: 0.8,
      }}
      className={className}
    >
      {children}
    </motion.div>
  );
}
