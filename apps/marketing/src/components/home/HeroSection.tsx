'use client';

import { motion } from 'framer-motion';
import { Button } from '@/components/ui/Button';

interface HeroSectionProps {
  schoolName: string;
  tagline: string;
  internalUrl: string;
}

export function HeroSection({ schoolName, tagline, internalUrl }: HeroSectionProps) {
  return (
    <section className="relative overflow-hidden pt-20 pb-28 bg-gradient-to-b from-blue-50/50 to-white">
      <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 text-center">
        <motion.div
          initial={{ opacity: 0, scale: 0.95 }}
          animate={{ opacity: 1, scale: 1 }}
          transition={{ duration: 0.5 }}
          className="inline-flex items-center gap-2 px-3 py-1.5 rounded-full bg-blue-100 text-blue-800 text-xs font-semibold mb-6"
        >
          <span>✦ Rentrée 2026/2027 : Inscriptions ouvertes</span>
        </motion.div>

        <motion.h1
          initial={{ opacity: 0, y: 20 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.6, delay: 0.1 }}
          className="text-4xl sm:text-6xl font-extrabold text-slate-950 tracking-tight max-w-4xl mx-auto"
        >
          Formez-vous aux métiers d'avenir à{' '}
          <span className="text-blue-600">{schoolName}</span>
        </motion.h1>

        <motion.p
          initial={{ opacity: 0, y: 20 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.6, delay: 0.2 }}
          className="mt-6 text-lg sm:text-xl text-slate-600 max-w-2xl mx-auto"
        >
          {tagline}. Cursus d’excellence en alternance et en initial, encadrés par des professionnels reconnus et certifiés.
        </motion.p>

        <motion.div
          initial={{ opacity: 0, y: 20 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.6, delay: 0.3 }}
          className="mt-10 flex flex-wrap items-center justify-center gap-4"
        >
          <a href="#contact">
            <Button variant="primary">Découvrir les formations</Button>
          </a>
          <a href={internalUrl} target="_blank" rel="noopener noreferrer">
            <Button variant="outline">Espace Étudiants & Équipe</Button>
          </a>
        </motion.div>
      </div>
    </section>
  );
}
