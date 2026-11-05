'use client';

import { useState, type ReactNode } from 'react';
import { motion, AnimatePresence } from 'framer-motion';

export interface TooltipProps {
  label: string;
  position?: 'right' | 'left' | 'top' | 'bottom';
  children: ReactNode;
  className?: string;
}

/**
 * Composant Tooltip / Infobulle M3 Expressive
 * Affiche une étiquette d'information flottante au survol ou au focus clavier.
 */
export function Tooltip({
  label,
  position = 'right',
  children,
  className = '',
}: TooltipProps) {
  const [isVisible, setIsVisible] = useState(false);

  // Décalage de position selon l'orientation choisie
  const positionClasses = {
    right: 'left-full ml-3 top-1/2 -translate-y-1/2',
    left: 'right-full mr-3 top-1/2 -translate-y-1/2',
    top: 'bottom-full mb-3 left-1/2 -translate-x-1/2',
    bottom: 'top-full mt-3 left-1/2 -translate-x-1/2',
  }[position];

  // Vecteur de translation initial/sortie pour l'animation ressort Framer Motion
  const motionDirection = {
    right: { x: -6, y: 0 },
    left: { x: 6, y: 0 },
    top: { x: 0, y: 6 },
    bottom: { x: 0, y: -6 },
  }[position];

  return (
    <div
      className={`relative inline-flex items-center justify-center ${className}`}
      onMouseEnter={() => setIsVisible(true)}
      onMouseLeave={() => setIsVisible(false)}
      onFocusCapture={() => setIsVisible(true)}
      onBlurCapture={() => setIsVisible(false)}
      onClickCapture={() => setIsVisible(false)}
    >
      {children}
      <AnimatePresence>
        {isVisible && (
          <motion.div
            role="tooltip"
            initial={{ opacity: 0, x: motionDirection.x, y: motionDirection.y, scale: 0.94 }}
            animate={{ opacity: 1, x: 0, y: 0, scale: 1 }}
            exit={{ opacity: 0, x: motionDirection.x, y: motionDirection.y, scale: 0.94 }}
            transition={{ type: 'spring', stiffness: 500, damping: 28 }}
            className={`absolute ${positionClasses} pointer-events-none z-50 whitespace-nowrap px-3.5 py-1.5 rounded-m bg-surface text-encre font-texte text-etiquette font-bold ring-2 ring-inset ring-trait select-none`}
          >
            {label}
          </motion.div>
        )}
      </AnimatePresence>
    </div>
  );
}
