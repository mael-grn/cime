'use client';

import { useState, useRef, useEffect, useCallback, type ReactNode, type KeyboardEvent } from 'react';
import { motion } from 'framer-motion';
import { ChevronDown, Check } from 'lucide-react';
import { forme, type NomForme } from '@/utils/formes';

export interface DropdownOption<T = string> {
  value: T;
  label: string;
  icon?: ReactNode;
  disabled?: boolean;
}

export interface DropdownProps<T extends string = string> {
  options: DropdownOption<T>[];
  value: T;
  onChange: (value: T) => void;
  id?: string;
  name?: string;
  label?: string;
  placeholder?: string;
  disabled?: boolean;
  error?: string;
  className?: string;
  variant?: 'tonal' | 'primary';
  checkShape?: NomForme;
}

/**
 * Dropdown global sur-mesure conforme à la charte Material 3 Expressive (DESIGN.md).
 *
 * Caractéristiques :
 * - Un seul conteneur : lorsqu'on clique pour étendre, le conteneur s'anime et affiche directement
 *   l'ensemble des possibilités en son sein.
 * - L'élément actif n'est pas séparé : il reste à sa position naturelle dans la liste ordonnée,
 *   mis en avant par un arrière-plan plein et des coins entièrement arrondis (rounded-full).
 * - Indicateur de sélection : check centré dans un conteneur blanc de forme Material 3 expressive.
 * - Padding généreux pour chaque élément.
 * - Minimalisme strict : aucun sous-titre ni description dans les éléments.
 * - Physique de ressorts Framer Motion (spring physics) sans transitions CSS.
 * - Support complet d'accessibilité (clavier, Escape, clic extérieur, select natif accessible).
 */
export function Dropdown<T extends string = string>({
  options,
  value,
  onChange,
  id,
  name,
  label,
  placeholder = 'Sélectionner...',
  disabled = false,
  error,
  className = '',
  variant = 'tonal',
  checkShape = 'cookie4',
}: DropdownProps<T>) {
  const [isOpen, setIsOpen] = useState(false);
  const containerRef = useRef<HTMLDivElement>(null);
  const optionsListRef = useRef<HTMLDivElement>(null);

  const selectedOption = options.find((opt) => opt.value === value);

  // Fermeture par clic à l'extérieur
  useEffect(() => {
    if (!isOpen) return;

    const handleClickOutside = (event: MouseEvent) => {
      if (containerRef.current && !containerRef.current.contains(event.target as Node)) {
        setIsOpen(false);
      }
    };

    document.addEventListener('mousedown', handleClickOutside);
    return () => {
      document.removeEventListener('mousedown', handleClickOutside);
    };
  }, [isOpen]);

  // Fermeture par touche Echap
  useEffect(() => {
    if (!isOpen) return;

    const handleKeyDown = (event: globalThis.KeyboardEvent) => {
      if (event.key === 'Escape') {
        setIsOpen(false);
      }
    };

    document.addEventListener('keydown', handleKeyDown);
    return () => {
      document.removeEventListener('keydown', handleKeyDown);
    };
  }, [isOpen]);

  const handleSelect = useCallback(
    (selectedValue: T) => {
      onChange(selectedValue);
      setIsOpen(false);
    },
    [onChange]
  );

  const handleTriggerKeyDown = (e: KeyboardEvent<HTMLButtonElement>) => {
    if (disabled) return;
    if (e.key === 'Enter' || e.key === ' ' || e.key === 'ArrowDown') {
      e.preventDefault();
      setIsOpen((prev) => !prev);
    }
  };

  const handleListKeyDown = (e: KeyboardEvent<HTMLDivElement>) => {
    if (e.key === 'Escape') {
      e.preventDefault();
      setIsOpen(false);
    }
  };

  // Styles de l'élément sélectionné selon la variante M3 Expressive
  const activeStyle =
    variant === 'primary'
      ? 'bg-primaire text-sur-primaire font-bold rounded-full'
      : 'bg-accent text-sur-accent font-bold rounded-full';

  // Couleur du check dans son conteneur blanc / surface
  const checkColorStyle = variant === 'primary' ? 'text-primaire' : 'text-sur-accent';

  return (
    <div className={`flex flex-col gap-1 w-full ${className}`}>
      {label && (
        <label htmlFor={id} className="text-etiquette text-encre-2 select-none">
          {label}
        </label>
      )}

      {/* Select natif masqué pour compatibilité accessibilité / formulaires / tests */}
      <select
        id={id}
        name={name}
        value={value}
        onChange={(e) => onChange(e.target.value as T)}
        disabled={disabled}
        className="sr-only"
        tabIndex={-1}
        aria-hidden="true"
      >
        {options.map((opt) => (
          <option key={String(opt.value)} value={String(opt.value)}>
            {opt.label}
          </option>
        ))}
      </select>

      {/* Conteneur avec hauteur fixe dans le flux HTML pour ne jamais déplacer le contenu sous-jacent */}
      <div ref={containerRef} className="relative w-full h-12">
        {/* Déclencheur au repos (occupe exactement la hauteur h-12 du flux) */}
        <motion.button
          type="button"
          id={id ? `${id}-trigger` : undefined}
          role="combobox"
          aria-haspopup="listbox"
          aria-expanded={isOpen}
          aria-controls={id ? `${id}-listbox` : undefined}
          disabled={disabled}
          onClick={() => !disabled && setIsOpen((prev) => !prev)}
          onKeyDown={handleTriggerKeyDown}
          whileHover={!disabled ? { scale: 1.01, borderRadius: 14 } : undefined}
          whileTap={!disabled ? { scale: 0.98 } : undefined}
          transition={{ type: 'spring', stiffness: 450, damping: 28 }}
          className={`w-full h-12 px-5 py-3 rounded-champ bg-surface-2 border border-trait flex items-center justify-between text-corps font-bold text-encre outline-none select-none ${
            disabled ? 'opacity-60 cursor-not-allowed' : 'cursor-pointer'
          }`}
        >
          <div className="flex items-center gap-3 truncate">
            {selectedOption?.icon && (
              <span className="shrink-0">{selectedOption.icon}</span>
            )}
            <span className="truncate">
              {selectedOption ? selectedOption.label : placeholder}
            </span>
          </div>
          <motion.div
            animate={{ rotate: isOpen ? 180 : 0 }}
            transition={{ type: 'spring', stiffness: 450, damping: 28 }}
          >
            <ChevronDown className="size-4 text-encre-2 shrink-0 ml-2" />
          </motion.div>
        </motion.button>

        {/* État étendu : conteneur unique en superposition absolue (z-30) sans impacter le flux de la page */}
        {isOpen && (
          <motion.div
            id={id ? `${id}-listbox` : undefined}
            ref={optionsListRef}
            role="listbox"
            aria-label={label || 'Options disponibles'}
            onKeyDown={handleListKeyDown}
            initial={{ opacity: 0, scale: 0.98, y: -2 }}
            animate={{ opacity: 1, scale: 1, y: 0 }}
            exit={{ opacity: 0, scale: 0.98, y: -2 }}
            transition={{ type: 'spring', stiffness: 450, damping: 30 }}
            className="absolute top-0 inset-x-0 z-30 w-full rounded-2xl bg-surface border-2 border-trait p-2 flex flex-col gap-1.5 overflow-hidden select-none max-h-80 overflow-y-auto"
          >
            {options.map((option, index) => {
              const isSelected = option.value === value;

              return (
                <motion.button
                  key={String(option.value)}
                  type="button"
                  role="option"
                  aria-selected={isSelected}
                  disabled={option.disabled}
                  onClick={() => !option.disabled && handleSelect(option.value)}
                  initial={{ opacity: 0, y: -3 }}
                  animate={{ opacity: 1, y: 0 }}
                  transition={{
                    type: 'spring',
                    stiffness: 500,
                    damping: 30,
                    delay: index * 0.015,
                  }}
                  whileHover={
                    !isSelected && !option.disabled
                      ? { scale: 1.015, x: 2, borderRadius: 14 }
                      : undefined
                  }
                  whileTap={!option.disabled ? { scale: 0.97 } : undefined}
                  className={`w-full min-h-12 px-5 py-3.5 text-corps flex items-center justify-between outline-none cursor-pointer ${
                    isSelected
                      ? activeStyle
                      : 'rounded-m text-encre font-medium hover:bg-surface-2 hover:text-encre'
                  } ${option.disabled ? 'opacity-40 cursor-not-allowed' : ''}`}
                >
                  <div className="flex items-center gap-3 truncate">
                    {option.icon && (
                      <span className="shrink-0">{option.icon}</span>
                    )}
                    <span className="truncate">{option.label}</span>
                  </div>

                  {isSelected && (
                    <motion.div
                      initial={{ scale: 0 }}
                      animate={{ scale: 1 }}
                      transition={{ type: 'spring', stiffness: 500, damping: 25 }}
                      className="relative shrink-0 size-7 ml-2 flex items-center justify-center"
                      data-testid="dropdown-check-container"
                    >
                      <svg
                        viewBox="0 0 100 100"
                        aria-hidden="true"
                        className="absolute inset-0 size-full fill-surface"
                      >
                        <path d={forme(checkShape)} />
                      </svg>
                      <Check className={`relative size-3.5 stroke-[2.5] ${checkColorStyle}`} />
                    </motion.div>
                  )}
                </motion.button>
              );
            })}
          </motion.div>
        )}
      </div>

      {error && <small className="text-mini text-sur-rose font-bold">{error}</small>}
    </div>
  );
}
