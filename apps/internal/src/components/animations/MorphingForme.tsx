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
  /**
   * Active la rotation saccadée Material 3 Expressive :
   * Tourne très lentement en palier et accélère brièvement (snap/boost) à chaque transition de forme.
   */
  rotationAccelereAuChangement?: boolean;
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
  rotationAccelereAuChangement = false,
  strokeClassName,
  strokeWidth,
}: MorphingFormeProps) {
  const shouldReduceMotion = useReducedMotion();
  const [isHovered, setIsHovered] = useState(false);

  // Détermination de l'animation de tracé (d)
  let pathAnimation;
  let pathTransition: Transition | undefined;

  const nbFormes = suite && suite.length > 1 ? suite.length : 0;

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

  // Animation de rotation (linéaire douce classique OU rythmée avec accélérations brèves par forme)
  let rotateAnimation;
  let rotateTransition: Transition | undefined;

  if (tourne && !shouldReduceMotion) {
    if (rotationAccelereAuChangement && nbFormes > 1) {
      // Pour chaque transition entre deux formes :
      // - Une phase de rotation très lente
      // - Une phase d'accélération vive synchronisée avec le changement de forme
      // Le total fait 360° sur toute la boucle.
      const angleParEtape = 360 / nbFormes;
      const keyframesRotate: number[] = [0];
      const times: number[] = [0];

      for (let i = 0; i < nbFormes; i++) {
        const stepBase = i / nbFormes;
        const nextStepBase = (i + 1) / nbFormes;
        // 80% du temps en rotation très lente (+20% de l'angle)
        // 20% du temps en accélération vive (+80% de l'angle restant)
        const tMid = stepBase + (nextStepBase - stepBase) * 0.75;
        const currentAngle = i * angleParEtape;
        const midAngle = currentAngle + angleParEtape * 0.2;
        const finalAngle = (i + 1) * angleParEtape;

        keyframesRotate.push(midAngle, finalAngle);
        times.push(tMid, nextStepBase);
      }

      rotateAnimation = { rotate: keyframesRotate };
      rotateTransition = {
        repeat: Infinity,
        duration: dureeMorph,
        times,
        ease: 'easeInOut',
      };
    } else {
      rotateAnimation = { rotate: 360 };
      rotateTransition = {
        repeat: Infinity,
        duration: dureeTourne,
        ease: 'linear',
      };
    }
  }

  return (
    <motion.svg
      viewBox="0 0 100 100"
      aria-hidden="true"
      onMouseEnter={() => setIsHovered(true)}
      onMouseLeave={() => setIsHovered(false)}
      animate={rotateAnimation}
      transition={rotateTransition}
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
