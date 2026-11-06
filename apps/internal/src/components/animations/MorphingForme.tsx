'use client';

import { useState } from 'react';
import { motion, useReducedMotion, type Transition } from 'framer-motion';
import { forme, type NomForme } from '@/utils/formes';

export interface MorphingFormeProps {
  nom?: NomForme;
  suite?: NomForme[];
  interactiveHover?: NomForme;
  className?: string;
  tourne?: boolean;
  dureeTourne?: number;
  dureeMorph?: number;
  /** Classe Tailwind de contour SVG (ex: stroke-trait/50, stroke-encre/10) */
  strokeClassName?: string;
  /** Épaisseur du contour SVG (par défaut 0 pour pas de bordure sauf si spécifié) */
  strokeWidth?: number;
}

/**
 * Composant de forme morphable M3 Expressive selon DESIGN.md Section 7 et Section 8.8.
 * Utilise Framer Motion exclusivement pour :
 * 1. Le morphing continu ou interactif entre tracés SVG (exactement 96 points).
 * 2. La rotation ambiante douce par ressorts sans CSS keyframes.
 * Respecte le paramètre système `prefers-reduced-motion`.
 */
export function MorphingForme({
  nom = 'cookie9',
  suite,
  interactiveHover,
  className = 'size-12 fill-primaire',
  tourne = false,
  dureeTourne = 30,
  dureeMorph = 12,
  strokeClassName,
  strokeWidth,
}: MorphingFormeProps) {
  const shouldReduceMotion = useReducedMotion();
  const [isHovered, setIsHovered] = useState(false);

  // Détermination de l'animation de tracé (d)
  let pathAnimation;
  let pathTransition: Transition | undefined;

  if (suite && suite.length > 1 && !shouldReduceMotion) {
    // Morphing continu en boucle fermé
    const loopSuite = [...suite, suite[0]!];
    const dKeyframes = loopSuite.map((s) => forme(s));
    pathAnimation = { d: dKeyframes };
    pathTransition = {
      duration: dureeMorph,
      repeat: Infinity,
      ease: 'easeInOut',
    };
  } else if (interactiveHover) {
    // Morphing interactif au survol
    pathAnimation = {
      d: isHovered && !shouldReduceMotion ? forme(interactiveHover) : forme(nom),
    };
    pathTransition = {
      type: 'spring',
      stiffness: 320,
      damping: 22,
    };
  } else {
    pathAnimation = { d: forme(nom) };
  }

  return (
    <motion.svg
      viewBox="0 0 100 100"
      aria-hidden="true"
      onMouseEnter={() => setIsHovered(true)}
      onMouseLeave={() => setIsHovered(false)}
      animate={
        tourne && !shouldReduceMotion
          ? { rotate: 360 }
          : undefined
      }
      transition={
        tourne && !shouldReduceMotion
          ? { repeat: Infinity, duration: dureeTourne, ease: 'linear' }
          : undefined
      }
      className={`shrink-0 select-none ${className}`}
    >
      <motion.path
        d={forme(nom)}
        animate={pathAnimation}
        transition={pathTransition}
        className={strokeClassName}
        strokeWidth={strokeWidth}
      />
    </motion.svg>
  );
}
