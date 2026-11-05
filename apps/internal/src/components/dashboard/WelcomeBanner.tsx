'use client';

import { motion } from 'framer-motion';
import { MorphingForme } from '@/components/animations/MorphingForme';
import { Button } from '@/components/ui/Button';
import { ArrowRight, Sparkles } from 'lucide-react';
import Link from 'next/link';

interface WelcomeBannerProps {
  schoolName: string;
}

/**
 * Bandeau d'accueil M3 Expressive selon DESIGN.md Section 8.8.
 * Seule zone de l'application où vit le décor animé morphable.
 * Toutes les transitions et animations sont gérées par Framer Motion (zéro CSS transition/keyframes).
 */
export function WelcomeBanner({ schoolName }: WelcomeBannerProps) {
  return (
    <section className="relative overflow-hidden grid grid-cols-1 md:grid-cols-2 gap-6 p-10 max-md:p-7 rounded-xxl max-md:rounded-xl bg-accent text-sur-accent">
      {/* Contenu textuel et actions interactives */}
      <div className="relative z-10 flex flex-col items-start justify-center gap-4">
        <div className="inline-flex items-center gap-2 px-3 py-1 rounded-full bg-surface text-primaire text-mini font-bold font-texte">
          <Sparkles className="size-3.5" />
          <span>Espace de gestion</span>
        </div>

        <h1 className="font-titre text-section text-sur-accent font-black tracking-tight leading-tight">
          {schoolName}
        </h1>

        <p className="text-corps-l text-sur-accent opacity-90 max-w-md font-texte">
          Bienvenue sur le portail intranet. Gérez l'ensemble des cours, utilisateurs et activités scolaires.
        </p>

        <div className="flex items-center gap-3 pt-2">
          <Link href="/secure/settings" tabIndex={-1}>
            <Button variant="primary" size="md">
              <span>Paramètres</span>
              <ArrowRight className="size-4" />
            </Button>
          </Link>
        </div>
      </div>

      {/* Décor animé M3 Expressive (aria-hidden, pointer-events-none, max 5 éléments selon DESIGN.md) */}
      <div
        aria-hidden="true"
        className="relative min-h-60 max-md:min-h-40 pointer-events-none flex items-center justify-center overflow-hidden"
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
    </section>
  );
}
