'use client';

import { type ReactNode, type KeyboardEvent } from 'react';
import { motion } from 'framer-motion';
import { forme, type NomForme } from '@/utils/formes';

export interface EntityCardAvatarProps {
  /** Forme SVG géométrique M3 Expressive */
  shape?: NomForme;
  /** Classe de couleur de fond Tailwind de la forme (ex: fill-menthe, fill-accent) */
  tonFill?: string;
  /** Classe de couleur de texte Tailwind des initiales (ex: text-sur-menthe, text-sur-accent) */
  tonEncre?: string;
  /** Initiales affichées au centre de la forme */
  initials: string;
  /** Classes CSS supplémentaires pour le conteneur de l'avatar */
  className?: string;
}

/**
 * Avatar stylisé Material 3 Expressive pour les cartes d'entités (Élèves, Parents, Membres...).
 */
export function EntityCardAvatar({
  shape = 'cookie9',
  tonFill = 'fill-menthe',
  tonEncre = 'text-sur-menthe',
  initials,
  className = '',
}: EntityCardAvatarProps) {
  return (
    <div
      className={`relative size-12 shrink-0 flex items-center justify-center ${className}`}
      aria-hidden="true"
    >
      <svg
        viewBox="0 0 100 100"
        className={`absolute inset-0 size-full ${tonFill}`}
        aria-hidden="true"
      >
        <path d={forme(shape)} />
      </svg>
      <span
        className={`relative font-titre text-carte font-extrabold select-none ${tonEncre}`}
      >
        {initials}
      </span>
    </div>
  );
}

export interface EntityCardProps {
  /** Nom complet ou titre principal de l'entité */
  title: string;
  /** Sous-titre ou métadonnée (ex: âge, email, classe...) */
  subtitle?: ReactNode;
  /** Icône ou composant avatar personnalisé à gauche */
  avatar?: ReactNode;
  /** Raccourci pour afficher un avatar par initiales et forme */
  initials?: string;
  /** Forme M3 de l'avatar si initials est fourni (défaut 'cookie9') */
  avatarShape?: NomForme;
  /** Classe de remplissage SVG de l'avatar (défaut 'fill-menthe') */
  avatarTonFill?: string;
  /** Classe de couleur de texte de l'avatar (défaut 'text-sur-menthe') */
  avatarTonEncre?: string;
  /** Contenu optionnel affiché en pied de carte (ex: numéro de téléphone, badges...) */
  footer?: ReactNode;
  /** Éléments additionnels dans le corps de la carte */
  children?: ReactNode;
  /** Action de clic */
  onClick?: () => void;
  /** Label accessible pour lecteur d'écran */
  ariaLabel?: string;
  /** Classes CSS supplémentaires */
  className?: string;
}

/**
 * Carte cliquable unifiée et réutilisable pour les entités (Élèves, Parents/Responsables, Membres...).
 * Respecte strictement DESIGN.md :
 * - bg-surface avec bordure ring-1 ring-inset ring-trait/60 et hover:ring-trait
 * - Rayon de courbure rounded-xl
 * - Animations et micro-interactions 100% Framer Motion (whileHover: y -3, whileTap: scale 0.99)
 * - Navigation accessible au clavier (Entrée / Espace)
 */
export function EntityCard({
  title,
  subtitle,
  avatar,
  initials,
  avatarShape = 'cookie9',
  avatarTonFill = 'fill-menthe',
  avatarTonEncre = 'text-sur-menthe',
  footer,
  children,
  onClick,
  ariaLabel,
  className = '',
}: EntityCardProps) {
  const isInteractive = Boolean(onClick);

  const handleKeyDown = (e: KeyboardEvent<HTMLDivElement>) => {
    if (!isInteractive) return;
    if (e.key === 'Enter' || e.key === ' ') {
      e.preventDefault();
      onClick?.();
    }
  };

  const resolvedAvatar =
    avatar ??
    (initials ? (
      <EntityCardAvatar
        initials={initials}
        shape={avatarShape}
        tonFill={avatarTonFill}
        tonEncre={avatarTonEncre}
      />
    ) : null);

  return (
    <motion.div
      layout
      role={isInteractive ? 'button' : undefined}
      tabIndex={isInteractive ? 0 : undefined}
      aria-label={ariaLabel || title}
      onClick={onClick}
      onKeyDown={handleKeyDown}
      whileHover={isInteractive ? { borderRadius: "28px", scale: 1.03 } : undefined}
      whileTap={isInteractive ? { scale: 0.99 } : undefined}
      initial={{ opacity: 0, scale: 0.96 }}
      animate={{ opacity: 1, scale: 1 }}
      exit={{ opacity: 0, scale: 0.96 }}
      transition={{ type: 'spring', stiffness: 350, damping: 25 }}
      className={`p-5 rounded-[100px]  ring-1 ring-inset ring-trait/60 hover:ring-trait bg-surface flex flex-col gap-4 relative overflow-hidden outline-none ${
        isInteractive ? 'cursor-pointer' : ''
      } ${className}`}
    >
      <div className="flex items-center gap-3.5 min-w-0">
        {resolvedAvatar}

        <div className="flex flex-col min-w-0 flex-1">
          <h3 className="font-titre text-carte font-extrabold text-encre truncate">
            {title}
          </h3>
          {subtitle && (
            <div className="mt-0.5 truncate">{subtitle}</div>
          )}
        </div>
      </div>

      {children}

      {footer && (
        <div className="pt-2 border-t border-trait/40">
          {footer}
        </div>
      )}
    </motion.div>
  );
}
