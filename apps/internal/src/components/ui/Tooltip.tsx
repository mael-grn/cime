'use client';

import { useState, useRef, type ReactNode, type MouseEvent } from 'react';
import { motion, AnimatePresence, useMotionValue, useSpring } from 'framer-motion';

export interface TooltipProps {
  label: string;
  children: ReactNode;
  className?: string;
}

/**
 * Composant Tooltip / Infobulle M3 Expressive
 * Suit le curseur de la souris lors du survol d'un élément interactif.
 */
export function Tooltip({
  label,
  children,
  className = '',
}: TooltipProps) {
  const [isVisible, setIsVisible] = useState(false);
  const triggerRef = useRef<HTMLDivElement>(null);

  // Valeurs de mouvement pour la position du curseur
  const mouseX = useMotionValue(0);
  const mouseY = useMotionValue(0);

  // Ressort Framer Motion pour un suivi fluide et direct sans à-coups
  const springConfig = { stiffness: 450, damping: 30 };
  const cursorX = useSpring(mouseX, springConfig);
  const cursorY = useSpring(mouseY, springConfig);

  const handleMouseEnter = (e: MouseEvent<HTMLDivElement>) => {
    const targetX = e.clientX + 16;
    const targetY = e.clientY - 14;
    mouseX.jump(targetX);
    mouseY.jump(targetY);
    cursorX.jump(targetX);
    cursorY.jump(targetY);
    setIsVisible(true);
  };

  const handleMouseMove = (e: MouseEvent<HTMLDivElement>) => {
    mouseX.set(e.clientX + 16);
    mouseY.set(e.clientY - 14);
  };

  const handleMouseLeave = () => {
    setIsVisible(false);
  };

  const handleFocus = () => {
    if (triggerRef.current) {
      const rect = triggerRef.current.getBoundingClientRect();
      const targetX = rect.right + 12;
      const targetY = rect.top + rect.height / 2 - 14;
      mouseX.jump(targetX);
      mouseY.jump(targetY);
      cursorX.jump(targetX);
      cursorY.jump(targetY);
    }
    setIsVisible(true);
  };

  const handleBlur = () => {
    setIsVisible(false);
  };

  const handleClick = () => {
    setIsVisible(false);
  };

  return (
    <div
      ref={triggerRef}
      className={`relative inline-flex items-center justify-center ${className}`}
      onMouseEnter={handleMouseEnter}
      onMouseMove={handleMouseMove}
      onMouseLeave={handleMouseLeave}
      onFocusCapture={handleFocus}
      onBlurCapture={handleBlur}
      onClickCapture={handleClick}
    >
      {children}
      <AnimatePresence>
        {isVisible && (
          <motion.div
            role="tooltip"
            initial={{ opacity: 0, scale: 0.92 }}
            animate={{ opacity: 1, scale: 1 }}
            exit={{ opacity: 0, scale: 0.92 }}
            transition={{ type: 'spring', stiffness: 500, damping: 30 }}
            style={{
              position: 'fixed',
              top: 0,
              left: 0,
              x: cursorX,
              y: cursorY,
            }}
            className="pointer-events-none z-50 whitespace-nowrap px-3.5 py-1.5 rounded-m bg-surface text-encre font-texte text-etiquette font-bold ring-2 ring-inset ring-trait select-none"
          >
            {label}
          </motion.div>
        )}
      </AnimatePresence>
    </div>
  );
}
