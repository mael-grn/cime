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
        className={`absolute inset-y-0 right-0 w-80 max-w-[45%] max-sm:w-full pointer-events-none overflow-hidden flex items-center justify-end ${className}`}
      >
        {/* Forme 1 : Morphing continu fluide en boucle avec fine bordure */}
        <div className="absolute -right-6 -top-6 size-48 max-sm:size-32">
          <MorphingForme
            suite={['cookie9', 'trefle', 'soleil', 'fleur', 'cookie7', 'pentagone']}
            dureeMorph={12}
            tourne={true}
            dureeTourne={28}
            strokeClassName="stroke-encre/10"
            strokeWidth={1.5}
            className="size-full fill-peche opacity-80"
          />
        </div>

        {/* Forme 2 : Soleil ciel tournant avec fine bordure */}
        <div className="absolute right-28 bottom-0 size-18 max-sm:size-12">
          <MorphingForme
            nom="soleil"
            tourne={true}
            dureeTourne={18}
            strokeClassName="stroke-encre/10"
            strokeWidth={1.5}
            className="size-full fill-ciel opacity-85"
          />
        </div>

        {/* Forme 3 : Trèfle menthe avec flottement doux et fine bordure */}
        <motion.div
          animate={{ y: [-4, 5, -4], rotate: [0, 8, 0] }}
          transition={{ duration: 5, repeat: Infinity, ease: 'easeInOut' }}
          className="absolute right-44 top-1 size-14 max-sm:size-10"
        >
          <MorphingForme
            nom="trefle"
            strokeClassName="stroke-encre/10"
            strokeWidth={1.5}
            className="size-full fill-menthe opacity-80"
          />
        </motion.div>

        {/* Forme 4 : Pastille flottante citron avec fine bordure */}
        <motion.div
          animate={{ y: [4, -5, 4], scale: [0.95, 1.05, 0.95] }}
          transition={{ duration: 4, repeat: Infinity, ease: 'easeInOut' }}
          className="absolute right-64 bottom-3 size-9 max-sm:hidden rounded-full bg-citron opacity-85 ring-1 ring-inset ring-encre/10"
        />
      </div>
    );
  }

  return (
    <div
      aria-hidden="true"
      className={`absolute inset-y-0 right-0 w-1/2 max-md:w-full pointer-events-none overflow-hidden flex items-center justify-center ${className}`}
    >
      {/* Forme principale morphable en boucle avec fine bordure */}
      <div className="absolute -right-8 -top-8 size-72 max-md:size-52">
        <MorphingForme
          suite={['cookie9', 'trefle', 'soleil', 'fleur', 'cookie7', 'pentagone']}
          dureeMorph={14}
          tourne={true}
          dureeTourne={35}
          strokeClassName="stroke-encre/10"
          strokeWidth={1.5}
          className="size-full fill-peche opacity-85"
        />
      </div>

      {/* Forme secondaire tournante ciel avec fine bordure */}
      <div className="absolute right-48 bottom-2 size-22 max-md:size-16">
        <MorphingForme
          nom="soleil"
          tourne={true}
          dureeTourne={20}
          strokeClassName="stroke-encre/10"
          strokeWidth={1.5}
          className="size-full fill-ciel opacity-80"
        />
      </div>

      {/* Forme tertiaire fleur menthe avec fine bordure */}
      <div className="absolute left-8 top-4 size-18 max-md:size-14">
        <MorphingForme
          nom="fleur"
          interactiveHover="cookie4"
          strokeClassName="stroke-encre/10"
          strokeWidth={1.5}
          className="size-full fill-menthe opacity-75"
        />
      </div>

      {/* Pastille citron flottante animée par ressort Framer Motion avec fine bordure */}
      <motion.div
        animate={{ y: [-4, 6, -4] }}
        transition={{ duration: 4, repeat: Infinity, ease: 'easeInOut' }}
        className="absolute left-1/3 bottom-6 size-11 rounded-full bg-citron opacity-85 ring-1 ring-inset ring-encre/10"
      />
    </div>
  );
}
