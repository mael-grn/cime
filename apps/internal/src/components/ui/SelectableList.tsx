'use client';

import { type ReactNode } from 'react';
import { motion } from 'framer-motion';

export interface SelectableListItemProps {
  id?: string;
  isSelected?: boolean;
  onClick?: () => void;
  leading?: ReactNode;
  title?: ReactNode;
  subtitle?: ReactNode;
  trailing?: ReactNode;
  children?: ReactNode;
  className?: string;
  ariaLabel?: string;
  disabled?: boolean;
  baseRadius?: number;
  hoverRadius?: number;
  selectedRadius?: number;
}

/**
 * Élément de liste sélectionnable avec micro-interactions Material 3 Expressive :
 * - Niveau 1 de foncé au survol (lorsque non sélectionné) avec animation du corner radius
 * - Niveau 2 de foncé une fois sélectionné avec corner radius "full" (pilule complète)
 * - Corner radius standard (non full) au repos
 * - Transitions fluides gérées exclusivement avec Framer Motion
 */
export function SelectableListItem({
  id,
  isSelected = false,
  onClick,
  leading,
  title,
  subtitle,
  trailing,
  children,
  className = '',
  ariaLabel,
  disabled = false,
  baseRadius = 16,
  hoverRadius = 26,
  selectedRadius = 9999,
}: SelectableListItemProps) {
  const isInteractive = Boolean(onClick) && !disabled;

  return (
    <motion.button
      key={id}
      layout
      type="button"
      disabled={disabled}
      aria-label={ariaLabel}
      aria-selected={isSelected}
      onClick={isInteractive ? onClick : undefined}
      initial={false}
      animate={{
        borderRadius: isSelected ? selectedRadius : baseRadius,
      }}
      whileHover={
        isInteractive
          ? {
              borderRadius: isSelected ? selectedRadius : hoverRadius,
            }
          : undefined
      }
      whileTap={
        isInteractive
          ? {
              scale: 0.99,
            }
          : undefined
      }
      transition={{
        type: 'spring',
        stiffness: 400,
        damping: 28,
      }}
      className={`w-full p-3 flex items-center justify-between text-left outline-none select-none ${
        isInteractive ? 'cursor-pointer' : 'cursor-default'
      } focus-visible:ring-2 focus-visible:ring-primaire ${
        isSelected
          ? 'bg-trait hover:bg-trait/85 ring-1 ring-inset ring-trait'
          : 'bg-surface-2 hover:bg-trait/45'
      } ${disabled ? 'opacity-50 cursor-not-allowed' : ''} ${className}`}
    >
      {children ? (
        children
      ) : (
        <>
          <div className="flex items-center gap-3 min-w-0">
            {leading && <div className="shrink-0">{leading}</div>}

            <div className="flex flex-col min-w-0">
              {title && (
                <span className="font-texte text-corps font-bold text-encre truncate">
                  {title}
                </span>
              )}
              {subtitle && (
                <span className="font-texte text-etiquette text-encre-2 truncate">
                  {subtitle}
                </span>
              )}
            </div>
          </div>

          {trailing && <div className="shrink-0 ml-3">{trailing}</div>}
        </>
      )}
    </motion.button>
  );
}

export interface SelectableListProps {
  children: ReactNode;
  className?: string;
  isLoading?: boolean;
  loadingMessage?: string;
  isEmpty?: boolean;
  emptyMessage?: string;
  emptyHint?: string;
}

/**
 * Conteneur de liste réutilisable avec gestion fluide des layouts Framer Motion,
 * états de chargement et états vides.
 */
export function SelectableList({
  children,
  className = '',
  isLoading = false,
  loadingMessage = 'Chargement...',
  isEmpty = false,
  emptyMessage = 'Aucun élément trouvé.',
  emptyHint,
}: SelectableListProps) {
  if (isLoading) {
    return (
      <div className="py-8 text-center font-texte text-corps font-bold text-encre-2">
        {loadingMessage}
      </div>
    );
  }

  if (isEmpty) {
    return (
      <div className="py-8 text-center flex flex-col items-center gap-2">
        <p className="font-texte text-corps font-bold text-encre-2">
          {emptyMessage}
        </p>
        {emptyHint && (
          <p className="font-texte text-etiquette text-encre-2">{emptyHint}</p>
        )}
      </div>
    );
  }

  return (
    <motion.div layout className={`flex flex-col gap-2 ${className}`}>
      {children}
    </motion.div>
  );
}
