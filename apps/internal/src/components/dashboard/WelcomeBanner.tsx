'use client';

import { HeroShapesDecor } from '@/components/animations/HeroShapesDecor';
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

      {/* Décor animé M3 Expressive partagé (aria-hidden, pointer-events-none) */}
      <HeroShapesDecor />
    </section>
  );
}
