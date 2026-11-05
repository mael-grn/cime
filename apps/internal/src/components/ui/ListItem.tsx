'use client';

import { type ReactNode, type ComponentType } from 'react';
import { motion } from 'framer-motion';
import { ChevronRight } from 'lucide-react';
import { forme, type NomForme } from '@/utils/formes';

export interface ListItemAvatarProps {
  shape?: NomForme;
  tonFill?: string;
  tonEncre?: string;
  initials?: string;
  icon?: ComponentType<{ className?: string }>;
  className?: string;
}

/**
 * Avatar Material 3 Expressive dédié aux éléments de liste.
 * Affiche une forme géométrique M3 avec des initiales ou une icône au centre.
 */
export function ListItemAvatar({
  shape = 'cookie9',
  tonFill = 'fill-accent',
  tonEncre = 'text-sur-accent',
  initials,
  icon: Icon,
  className = '',
}: ListItemAvatarProps) {
  return (
    <div
      className={`relative size-12 shrink-0 flex items-center justify-center ${className}`}
      aria-hidden="true"
    >
      <svg
        viewBox="0 0 100 100"
        aria-hidden="true"
        className={`absolute inset-0 size-full ${tonFill}`}
      >
        <path d={forme(shape)} />
      </svg>
      {initials && (
        <span
          className={`relative font-titre text-corps-l font-bold select-none ${tonEncre}`}
        >
          {initials}
        </span>
      )}
      {Icon && !initials && (
        <Icon className={`relative size-5 ${tonEncre}`} />
      )}
    </div>
  );
}

export interface ListItemProps {
  /** Titre ou libellé principal de la rangée */
  title: ReactNode;
  /** Sous-titre ou information secondaire (email, date, classe...) */
  subtitle?: ReactNode;
  /** Élément visuel à gauche (ListItemAvatar, icône, badge, etc.) */
  leading?: ReactNode;
  /** Éléments à droite (badges, statuts, actions...) */
  trailing?: ReactNode;
  /** Affiche ou masque l'icône chevron de navigation à droite */
  showChevron?: boolean;
  /** Marque l'élément comme actif / sélectionné dans la liste */
  isSelected?: boolean;
  /** Désactive l'interactivité */
  disabled?: boolean;
  /** Callback déclenché au clic */
  onClick?: () => void;
  /** Classes CSS supplémentaires pour le conteneur */
  className?: string;
  /** Libellé d'accessibilité ARIA */
  ariaLabel?: string;
  /** Rôle ARIA optionnel */
  role?: string;
}

/**
 * Composant de rangée de liste interactive Material 3 Expressive réutilisable.
 * Convient à toutes les listes de l'application (membres, élèves, parents, cours...).
 * Propose des micro-interactions de courbure et d'échelle avec Framer Motion.
 */
export function ListItem({
  title,
  subtitle,
  leading,
  trailing,
  showChevron = true,
  isSelected = false,
  disabled = false,
  onClick,
  className = '',
  ariaLabel,
  role,
}: ListItemProps) {
  const isInteractive = Boolean(onClick) && !disabled;

  return (
    <motion.button
      type="button"
      role={role}
      disabled={disabled}
      aria-label={ariaLabel}
      aria-selected={isSelected ? true : undefined}
      onClick={
        isInteractive
          ? (e) => {
              (e.currentTarget as HTMLButtonElement).blur();
              onClick?.();
            }
          : undefined
      }
      initial={{ borderRadius: 16 }}
      animate={{
        borderRadius: 16,
        scale: 1,
      }}
      whileHover={
        isInteractive
          ? {
              borderRadius: 32,
            }
          : undefined
      }
      whileTap={
        isInteractive
          ? {
              scale: 0.98,
              borderRadius: 16,
            }
          : undefined
      }
      transition={{ type: 'spring', stiffness: 400, damping: 25 }}
      className={`w-full p-4 flex items-center justify-between text-left outline-none select-none ${
        isInteractive ? 'cursor-pointer' : 'cursor-default'
      } focus-visible:ring-2 focus-visible:ring-primaire ${
        isSelected
          ? 'bg-surface-2 ring-2 ring-inset ring-primaire'
          : 'bg-surface hover:bg-surface-2 ring-1 ring-inset ring-trait'
      } ${disabled ? 'opacity-50 cursor-not-allowed' : ''} ${className}`}
    >
      {/* Contenu principal : Leading + Titre/Sous-titre */}
      <div className="flex items-center gap-4 min-w-0">
        {leading && <div className="shrink-0">{leading}</div>}

        <div className="flex flex-col min-w-0">
          <div className="font-bold text-corps-l text-encre truncate">
            {title}
          </div>
          {subtitle && (
            <div className="text-mini text-encre-2 truncate font-texte">
              {subtitle}
            </div>
          )}
        </div>
      </div>

      {/* Trailing & Chevron */}
      {(trailing || (showChevron && isInteractive)) && (
        <div className="flex items-center gap-3 shrink-0 ml-4">
          {trailing}
          {showChevron && isInteractive && (
            <ChevronRight className="size-5 text-encre-2" />
          )}
        </div>
      )}
    </motion.button>
  );
}
