'use client';

import { motion } from 'framer-motion';
import { MorphingForme } from '@/components/animations/MorphingForme';

export interface HeroShapesDecorProps {
  className?: string;
  compact?: boolean;
}

/**
 * Décor animé M3 Expressive partagé pour les bandeaux d'en-tête (WelcomeBanner, StudentDetail, etc.).
 * Conforme à DESIGN.md Section 8.8 (max 5 éléments, Framer Motion exclusivement).
 */
export function HeroShapesDecor({ className = '', compact = false }: HeroShapesDecorProps) {
  if (compact) {
    return (
      <div
        aria-hidden="true"
        className={`relative sm:h-36 sm:w-80 max-sm:h-24 max-sm:w-full pointer-events-none overflow-hidden flex items-center justify-end ${className}`}
      >
        {/* Forme 1 : Morphing continu fluide en boucle */}
        <div className="absolute -right-4 -top-6 size-44 max-sm:size-28">
          <MorphingForme
            suite={['cookie9', 'trefle', 'soleil', 'fleur', 'cookie7', 'pentagone']}
            dureeMorph={12}
            tourne={true}
            dureeTourne={28}
            className="size-full fill-peche opacity-80"
          />
        </div>

        {/* Forme 2 : Soleil ciel tournant */}
        <div className="absolute right-28 bottom-1 size-16 max-sm:size-10">
          <MorphingForme
            nom="soleil"
            tourne={true}
            dureeTourne={18}
            className="size-full fill-ciel opacity-85"
          />
        </div>

        {/* Forme 3 : Trèfle menthe avec flottement doux */}
        <motion.div
          animate={{ y: [-4, 5, -4], rotate: [0, 8, 0] }}
          transition={{ duration: 5, repeat: Infinity, ease: 'easeInOut' }}
          className="absolute right-44 top-2 size-12 max-sm:size-8"
        >
          <MorphingForme
            nom="trefle"
            className="size-full fill-menthe opacity-80"
          />
        </motion.div>

        {/* Forme 4 : Pastille flottante citron */}
        <motion.div
          animate={{ y: [4, -5, 4], scale: [0.95, 1.05, 0.95] }}
          transition={{ duration: 4, repeat: Infinity, ease: 'easeInOut' }}
          className="absolute right-64 bottom-4 size-8 max-sm:hidden rounded-full bg-citron opacity-85"
        />
      </div>
    );
  }

  return (
    <div
      aria-hidden="true"
      className={`relative min-h-60 max-md:min-h-40 pointer-events-none flex items-center justify-center overflow-hidden ${className}`}
    >
      {/* Forme principale morphable en boucle (DESIGN.md line 1082) */}
      <div className="absolute -right-6 -top-6 size-64 max-md:size-48">
        <MorphingForme
          suite={['cookie9', 'trefle', 'soleil', 'fleur', 'cookie7', 'pentagone']}
          dureeMorph={14}
          tourne={true}
          dureeTourne={35}
          className="size-full fill-peche opacity-85"
        />
      </div>

      {/* Forme secondaire tournante ciel (DESIGN.md line 1085) */}
      <div className="absolute right-48 bottom-4 size-20 max-md:size-14">
        <MorphingForme
          nom="soleil"
          tourne={true}
          dureeTourne={20}
          className="size-full fill-ciel opacity-80"
        />
      </div>

      {/* Forme tertiaire fleur menthe */}
      <div className="absolute left-8 top-6 size-16 max-md:size-12">
        <MorphingForme
          nom="fleur"
          interactiveHover="cookie4"
          className="size-full fill-menthe opacity-75"
        />
      </div>

      {/* Pastille citron flottante animée par ressort Framer Motion */}
      <motion.div
        animate={{ y: [-4, 6, -4] }}
        transition={{ duration: 4, repeat: Infinity, ease: 'easeInOut' }}
        className="absolute left-1/3 bottom-8 size-10 rounded-full bg-citron opacity-85"
      />
    </div>
  );
}
