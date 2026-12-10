'use client';

import type { ReactNode } from 'react';
import { usePathname } from 'next/navigation';
import { motion, AnimatePresence } from 'framer-motion';

export interface PageTransitionProps {
  children: ReactNode;
  className?: string;
}

/**
 * Composant de transition globale pour l'apparition des pages et sous-pages.
 * Anime l'arrivée en fondu depuis la droite (x: 32 -> 0, opacity: 0 -> 1)
 * sans animer la page précédente qui s'efface naturellement, via AnimatePresence
 * basé sur la route active (pathname).
 */
export function PageTransition({ children, className = 'w-full' }: PageTransitionProps) {
  const pathname = usePathname();

  return (
    <AnimatePresence mode="popLayout" initial={true}>
      <motion.div
        key={pathname}
        initial={{ opacity: 0, x: 36 }}
        animate={{ opacity: 1, x: 0 }}
        transition={{
          type: 'spring',
          stiffness: 300,
          damping: 28,
          mass: 0.8,
        }}
        className={className}
      >
        {children}
      </motion.div>
    </AnimatePresence>
  );
}
