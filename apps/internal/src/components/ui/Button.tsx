'use client';

import { motion, AnimatePresence } from 'framer-motion';
import type { ReactNode } from 'react';
import { MorphingForme } from '@/components/animations/MorphingForme';
import type { NomForme } from '@/utils/formes';

export interface ButtonProps {
  children: ReactNode;
  variant?: 'primary' | 'secondary' | 'danger' | 'outline' | 'tonal';
  size?: 'sm' | 'md' | 'lg';
  type?: 'button' | 'submit' | 'reset';
  form?: string;
  onClick?: () => void;
  disabled?: boolean;
  /** État de chargement avec métamorphose en spinner organique M3 Expressive */
  isLoading?: boolean;
  className?: string;
  ariaLabel?: string;
}

const M3_LOADING_SHAPES: NomForme[] = [
  'cookie7',
  'soleil',
  'trefle',
  'pentagone',
  'fleur',
  'cookie4',
  'triangle',
  'cookie9',
];

export function Button({
  children,
  variant = 'primary',
  size = 'md',
  type = 'button',
  form,
  onClick,
  disabled = false,
  isLoading = false,
  className = '',
  ariaLabel,
}: ButtonProps) {
  // Dimensions et rayons selon la taille (DESIGN.md Section 8.1)
  const sizeConfig = {
    sm: {
      height: 'h-10',
      padding: 'px-4',
      fontSize: 'text-corps',
      loadingSize: 'size-5',
      restingRadius: 20,
      hoverRadius: 12,
      tapRadius: 8,
      loadingRadius: 20,
    },
    md: {
      height: 'h-12',
      padding: 'px-6',
      fontSize: 'text-bouton',
      loadingSize: 'size-6',
      restingRadius: 24,
      hoverRadius: 14,
      tapRadius: 10,
      loadingRadius: 24,
    },
    lg: {
      height: 'h-14',
      padding: 'px-8',
      fontSize: 'text-bouton font-bold',
      loadingSize: 'size-7',
      restingRadius: 28,
      hoverRadius: 16,
      tapRadius: 12,
      loadingRadius: 28,
    },
  }[size];

  const variantClasses = {
    primary: 'bg-primaire text-sur-primaire',
    secondary: 'bg-surface-2 text-encre',
    tonal: 'bg-accent text-sur-accent',
    danger: 'bg-rose text-sur-rose',
    outline: 'bg-transparent text-primaire ring-2 ring-inset ring-trait hover:ring-primaire',
  }[variant];

  // Couleur du morphing de chargement calquée sur la couleur du texte de la variante
  const morphFillClass = {
    primary: 'fill-sur-primaire',
    secondary: 'fill-encre',
    tonal: 'fill-sur-accent',
    danger: 'fill-sur-rose',
    outline: 'fill-primaire',
  }[variant];

  const isButtonDisabled = disabled || isLoading;

  const baseClasses =
    'group inline-flex items-center justify-center font-texte outline-none overflow-hidden select-none relative';

  const stateClasses = isButtonDisabled
    ? isLoading
      ? 'cursor-wait'
      : 'bg-surface-2 text-encre-2 cursor-not-allowed opacity-70'
    : 'cursor-pointer';

  return (
    <motion.button
      type={type}
      form={form}
      onClick={isButtonDisabled ? undefined : onClick}
      disabled={isButtonDisabled}
      aria-busy={isLoading ? true : undefined}
      aria-label={ariaLabel}
      initial={{ borderRadius: sizeConfig.restingRadius }}
      animate={{
        borderRadius: isLoading ? sizeConfig.loadingRadius : sizeConfig.restingRadius,
        scale: 1,
      }}
      whileHover={
        isButtonDisabled
          ? undefined
          : { scale: 1.02, borderRadius: sizeConfig.hoverRadius }
      }
      whileTap={
        isButtonDisabled
          ? undefined
          : { scale: 0.94, borderRadius: sizeConfig.tapRadius }
      }
      transition={{ type: 'spring', stiffness: 500, damping: 28 }}
      className={`${baseClasses} ${stateClasses} ${sizeConfig.height} ${sizeConfig.fontSize} ${variantClasses} ${
        isLoading ? 'aspect-square px-0' : sizeConfig.padding
      } ${className}`}
    >
      <AnimatePresence mode="popLayout" initial={false}>
        {isLoading ? (
          <motion.div
            key="button-loading"
            initial={{ opacity: 0, scale: 0.5, rotate: -45 }}
            animate={{ opacity: 1, scale: 1, rotate: 0 }}
            exit={{ opacity: 0, scale: 0.5, rotate: 45 }}
            transition={{
              type: 'spring',
              stiffness: 400,
              damping: 24,
            }}
            className="flex items-center justify-center"
            role="status"
            aria-label="Chargement en cours"
          >
            <MorphingForme
              suite={M3_LOADING_SHAPES}
              dureeMorph={6.4}
              tourne={true}
              rotationAccelereAuChangement={true}
              className={`${sizeConfig.loadingSize} ${morphFillClass}`}
            />
          </motion.div>
        ) : (
          <motion.span
            key="button-content"
            initial={{ opacity: 0, scale: 0.8 }}
            animate={{ opacity: 1, scale: 1 }}
            exit={{ opacity: 0, scale: 0.8 }}
            transition={{
              type: 'spring',
              stiffness: 450,
              damping: 26,
            }}
            className="inline-flex items-center justify-center gap-2 w-full"
          >
            {children}
          </motion.span>
        )}
      </AnimatePresence>
    </motion.button>
  );
}
