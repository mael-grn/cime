'use client';

import { useEffect, useState } from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import { forme, type NomForme } from '@/utils/formes';

export interface FullscreenSuccessAnimationProps {
  isOpen: boolean;
  studentName: string;
  onComplete: () => void;
}

interface Particle {
  id: number;
  forme: NomForme;
  tonFill: string;
  x: number;
  y: number;
  scale: number;
  rotate: number;
}

const CELEBRATION_PARTICLES: Particle[] = [
  { id: 1, forme: 'cookie4', tonFill: 'fill-peche', x: -95, y: -75, scale: 0.85, rotate: -25 },
  { id: 2, forme: 'fleur', tonFill: 'fill-lilas', x: 90, y: -80, scale: 0.95, rotate: 45 },
  { id: 3, forme: 'pentagone', tonFill: 'fill-citron', x: -105, y: 45, scale: 0.75, rotate: 30 },
  { id: 4, forme: 'soleil', tonFill: 'fill-ciel', x: 100, y: 50, scale: 0.85, rotate: -40 },
  { id: 5, forme: 'trefle', tonFill: 'fill-menthe', x: 0, y: -100, scale: 0.8, rotate: 15 },
  { id: 6, forme: 'cookie9', tonFill: 'fill-rose', x: -55, y: 90, scale: 0.85, rotate: -15 },
  { id: 7, forme: 'cookie7', tonFill: 'fill-lilas', x: 65, y: 85, scale: 0.75, rotate: 60 },
];

/**
 * Animation de validation d'inscription d'élève avec arrière-plan assombri
 * et carte festive Material 3 Expressive, rythmée et courte (1,3 s).
 */
export function FullscreenSuccessAnimation({
  isOpen,
  studentName,
  onComplete,
}: FullscreenSuccessAnimationProps) {
  const [currentShape, setCurrentShape] = useState<NomForme>('trefle');

  useEffect(() => {
    if (!isOpen) return;

    // Morphing successif et rapide de la forme centrale
    const timer1 = setTimeout(() => setCurrentShape('cookie7'), 250);
    const timer2 = setTimeout(() => setCurrentShape('soleil'), 550);

    // Fin d'animation raccourcie (1,3 seconde au lieu de 2,3 s)
    const endTimer = setTimeout(() => {
      onComplete();
    }, 1300);

    return () => {
      clearTimeout(timer1);
      clearTimeout(timer2);
      clearTimeout(endTimer);
    };
  }, [isOpen, onComplete]);

  return (
    <AnimatePresence>
      {isOpen && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4">
          {/* Arrière-plan assombri qui isole et distingue nettement l'animation du reste de l'application */}
          <motion.div
            initial={{ opacity: 0 }}
            animate={{ opacity: 0.65 }}
            exit={{ opacity: 0 }}
            transition={{ duration: 0.18 }}
            onClick={onComplete}
            className="fixed inset-0 bg-encre cursor-pointer"
            aria-hidden="true"
          />

          {/* Carte centrale contrastée et festive */}
          <motion.div
            role="dialog"
            aria-label="Confirmation d'inscription"
            initial={{ opacity: 0, scale: 0.88, y: 14 }}
            animate={{ opacity: 1, scale: 1, y: 0 }}
            exit={{ opacity: 0, scale: 0.88, y: 14 }}
            transition={{ type: 'spring', stiffness: 420, damping: 26 }}
            onClick={onComplete}
            className="relative z-10 w-full max-w-md bg-surface rounded-xxl ring-2 ring-inset ring-trait p-8 sm:p-10 flex flex-col items-center text-center cursor-pointer select-none overflow-hidden"
          >
            {/* Particules festives en éclat autour du centre */}
            <div className="relative flex items-center justify-center my-2">
              {CELEBRATION_PARTICLES.map((p) => (
                <motion.div
                  key={p.id}
                  initial={{ opacity: 0, x: 0, y: 0, scale: 0 }}
                  animate={{
                    opacity: [0, 1, 1],
                    x: p.x,
                    y: p.y,
                    scale: p.scale,
                    rotate: [0, p.rotate],
                  }}
                  transition={{
                    type: 'spring',
                    stiffness: 380,
                    damping: 22,
                    delay: 0.08 + p.id * 0.02,
                  }}
                  className="absolute size-9 pointer-events-none"
                >
                  <svg viewBox="0 0 100 100" className={`size-full ${p.tonFill}`}>
                    <path d={forme(p.forme)} />
                  </svg>
                </motion.div>
              ))}

              {/* Forme centrale animée M3 Expressive en menthe (succès) */}
              <motion.div
                initial={{ scale: 0, rotate: -40 }}
                animate={{ scale: 1, rotate: 0 }}
                transition={{ type: 'spring', stiffness: 380, damping: 22 }}
                className="relative size-32 sm:size-36 flex items-center justify-center pointer-events-none"
              >
                <svg viewBox="0 0 100 100" className="absolute inset-0 size-full fill-menthe">
                  <motion.path
                    d={forme(currentShape)}
                    animate={{ d: forme(currentShape) }}
                    transition={{ type: 'spring', stiffness: 320, damping: 22 }}
                  />
                </svg>

                {/* Icône Check animée au tracé SVG */}
                <svg
                  viewBox="0 0 24 24"
                  fill="none"
                  stroke="currentColor"
                  strokeWidth={3}
                  strokeLinecap="round"
                  strokeLinejoin="round"
                  className="relative z-10 size-16 sm:size-20 text-sur-menthe"
                >
                  <motion.path
                    d="M5 13l4 4L19 7"
                    initial={{ pathLength: 0, opacity: 0 }}
                    animate={{ pathLength: 1, opacity: 1 }}
                    transition={{
                      pathLength: { type: 'spring', stiffness: 400, damping: 24, delay: 0.1 },
                      opacity: { duration: 0.08, delay: 0.1 },
                    }}
                  />
                </svg>
              </motion.div>
            </div>

            {/* Titres et félicitations */}
            <motion.div
              initial={{ opacity: 0, y: 12 }}
              animate={{ opacity: 1, y: 0 }}
              transition={{ type: 'spring', stiffness: 420, damping: 26, delay: 0.16 }}
              className="flex flex-col items-center text-center mt-6 gap-2 pointer-events-none"
            >
              <h2 className="font-titre text-section font-extrabold text-encre">
                Élève enregistré avec succès !
              </h2>
              <p className="font-texte text-corps font-bold text-encre-2">
                {studentName} a été ajouté au registre scolaire.
              </p>
            </motion.div>
          </motion.div>
        </div>
      )}
    </AnimatePresence>
  );
}
