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
  { id: 1, forme: 'cookie4', tonFill: 'fill-peche', x: -140, y: -120, scale: 0.9, rotate: -25 },
  { id: 2, forme: 'fleur', tonFill: 'fill-lilas', x: 130, y: -130, scale: 1.1, rotate: 45 },
  { id: 3, forme: 'pentagone', tonFill: 'fill-citron', x: -160, y: 70, scale: 0.8, rotate: 30 },
  { id: 4, forme: 'soleil', tonFill: 'fill-ciel', x: 150, y: 80, scale: 1.0, rotate: -40 },
  { id: 5, forme: 'trefle', tonFill: 'fill-menthe', x: 0, y: -160, scale: 0.85, rotate: 15 },
  { id: 6, forme: 'cookie9', tonFill: 'fill-rose', x: -80, y: 150, scale: 0.95, rotate: -15 },
  { id: 7, forme: 'cookie7', tonFill: 'fill-lilas', x: 90, y: 140, scale: 0.75, rotate: 60 },
];

/**
 * Animation plein écran de validation d'inscription d'élève.
 * Utilise des formes Material 3 Expressive animées avec Framer Motion.
 */
export function FullscreenSuccessAnimation({
  isOpen,
  studentName,
  onComplete,
}: FullscreenSuccessAnimationProps) {
  const [currentShape, setCurrentShape] = useState<NomForme>('trefle');

  useEffect(() => {
    if (!isOpen) return;

    // Morphing successif de la forme centrale
    const timer1 = setTimeout(() => setCurrentShape('cookie7'), 400);
    const timer2 = setTimeout(() => setCurrentShape('soleil'), 900);

    // Fin d'animation après 2,2 secondes
    const endTimer = setTimeout(() => {
      onComplete();
    }, 2300);

    return () => {
      clearTimeout(timer1);
      clearTimeout(timer2);
      clearTimeout(endTimer);
    };
  }, [isOpen, onComplete]);

  return (
    <AnimatePresence>
      {isOpen && (
        <motion.div
          role="dialog"
          aria-label="Confirmation d'inscription"
          initial={{ opacity: 0 }}
          animate={{ opacity: 1 }}
          exit={{ opacity: 0 }}
          transition={{ duration: 0.25 }}
          onClick={onComplete}
          className="fixed inset-0 z-50 flex flex-col items-center justify-center bg-fond/95 cursor-pointer select-none p-6"
        >
          {/* Particules festives en éclat autour du centre */}
          <div className="relative flex items-center justify-center">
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
                  stiffness: 350,
                  damping: 22,
                  delay: 0.15 + p.id * 0.03,
                }}
                className="absolute size-10 pointer-events-none"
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
              transition={{ type: 'spring', stiffness: 350, damping: 20 }}
              className="relative size-40 md:size-48 flex items-center justify-center pointer-events-none"
            >
              <svg viewBox="0 0 100 100" className="absolute inset-0 size-full fill-menthe">
                <motion.path
                  d={forme(currentShape)}
                  animate={{ d: forme(currentShape) }}
                  transition={{ type: 'spring', stiffness: 300, damping: 22 }}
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
                className="relative z-10 size-20 md:size-24 text-sur-menthe"
              >
                <motion.path
                  d="M5 13l4 4L19 7"
                  initial={{ pathLength: 0, opacity: 0 }}
                  animate={{ pathLength: 1, opacity: 1 }}
                  transition={{
                    pathLength: { type: 'spring', stiffness: 350, damping: 24, delay: 0.25 },
                    opacity: { duration: 0.1, delay: 0.25 },
                  }}
                />
              </svg>
            </motion.div>
          </div>

          {/* Titres et félicitations */}
          <motion.div
            initial={{ opacity: 0, y: 20 }}
            animate={{ opacity: 1, y: 0 }}
            transition={{ type: 'spring', stiffness: 400, damping: 25, delay: 0.3 }}
            className="flex flex-col items-center text-center mt-8 gap-2 pointer-events-none"
          >
            <h2 className="font-titre text-section font-extrabold text-encre">
              Élève enregistré avec succès !
            </h2>
            <p className="font-texte text-corps font-bold text-encre-2">
              {studentName} a été ajouté au registre scolaire.
            </p>
          </motion.div>
        </motion.div>
      )}
    </AnimatePresence>
  );
}
