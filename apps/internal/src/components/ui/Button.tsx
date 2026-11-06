'use client';

import { motion } from 'framer-motion';
import type { ReactNode } from 'react';

export interface ButtonProps {
  children: ReactNode;
  variant?: 'primary' | 'secondary' | 'danger' | 'outline' | 'tonal';
  size?: 'sm' | 'md' | 'lg';
  type?: 'button' | 'submit' | 'reset';
  onClick?: () => void;
  disabled?: boolean;
  className?: string;
  layoutId?: string;
}

export function Button({
  children,
  variant = 'primary',
  size = 'md',
  type = 'button',
  onClick,
  disabled = false,
  className = '',
  layoutId,
}: ButtonProps) {
  // Dimensions et rayons selon la taille (DESIGN.md Section 8.1)
  // Utilisation de valeurs numériques exactes pour permettre à Framer Motion
  // d'animer immédiatement le changement de courbure sans délai ni conflit CSS.
  const sizeConfig = {
    sm: { height: 'h-10 px-4 text-corps', restingRadius: 20, hoverRadius: 12, tapRadius: 8 },
    md: { height: 'h-12 px-6 text-bouton', restingRadius: 24, hoverRadius: 14, tapRadius: 10 },
    lg: { height: 'h-14 px-8 text-bouton font-bold', restingRadius: 28, hoverRadius: 16, tapRadius: 12 },
  }[size];

  const variantClasses = {
    primary: 'bg-primaire text-sur-primaire',
    secondary: 'bg-surface-2 text-encre',
    tonal: 'bg-accent text-sur-accent',
    danger: 'bg-rose text-sur-rose',
    outline: 'bg-transparent text-primaire ring-2 ring-inset ring-trait hover:ring-primaire',
  }[variant];

  // Note : aucune classe CSS rounded-* statique pour laisser Framer Motion piloter
  // à 100% l'interpolation de border-radius dès la frame 0 sans aucun délai.
  const baseClasses =
    'group inline-flex items-center justify-center gap-2 font-texte cursor-pointer disabled:bg-surface-2 disabled:text-encre-2 disabled:cursor-not-allowed outline-none';

  return (
    <motion.button
      type={type}
      layoutId={layoutId}
      onClick={onClick}
      disabled={disabled}
      initial={{ borderRadius: sizeConfig.restingRadius }}
      animate={{ borderRadius: sizeConfig.restingRadius, scale: 1 }}
      whileHover={
        disabled
          ? undefined
          : { scale: 1.02, borderRadius: sizeConfig.hoverRadius }
      }
      whileTap={
        disabled
          ? undefined
          : { scale: 0.94, borderRadius: sizeConfig.tapRadius }
      }
      transition={{ type: 'spring', stiffness: 500, damping: 28 }}
      className={`${baseClasses} ${sizeConfig.height} ${variantClasses} ${className}`}
    >
      {children}
    </motion.button>
  );
}
