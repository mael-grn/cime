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
 * - Morphing d'expansion continu : c'est le bouton lui-même qui se déploie de sa forme initiale
 *   (h-12, rounded-champ, bg-surface-2) vers sa forme étendue (rounded-2xl, bg-surface) avec Framer Motion.
 * - Préservation stricte du flux HTML : le conteneur parent conserve toujours exactement sa hauteur h-12.
 * - L'élément actif n'est pas séparé : il reste à sa position naturelle dans la liste ordonnée,
 *   mis en avant par un arrière-plan plein et des coins entièrement arrondis (rounded-full).
 * - Indicateur de sélection : check centré dans un conteneur blanc/surface de forme Material 3 expressive.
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
        {/* Élément unique qui se déploie : morphing du bouton vers le menu complet sans superposition apparente */}
        <motion.div
          layout
          id={id ? `${id}-listbox` : undefined}
          ref={optionsListRef}
          role={isOpen ? 'listbox' : undefined}
          aria-label={isOpen ? label || 'Options disponibles' : undefined}
          onKeyDown={isOpen ? handleListKeyDown : undefined}
          initial={false}
          animate={{
            borderRadius: isOpen ? 16 : 18,
          }}
          transition={{
            layout: { type: 'spring', stiffness: 450, damping: 32 },
            borderRadius: { type: 'spring', stiffness: 450, damping: 32 },
          }}
          className={`absolute top-0 inset-x-0 w-full overflow-hidden select-none ${
            isOpen
              ? 'z-30 bg-surface border-2 border-trait p-2 shadow-sm max-h-80 overflow-y-auto'
              : 'z-10 bg-surface-2 border border-trait h-12'
          }`}
        >
          {!isOpen ? (
            <motion.button
              layout="position"
              type="button"
              id={id ? `${id}-trigger` : undefined}
              role="combobox"
              aria-haspopup="listbox"
              aria-expanded={false}
              aria-controls={id ? `${id}-listbox` : undefined}
              disabled={disabled}
              onClick={() => !disabled && setIsOpen(true)}
              onKeyDown={handleTriggerKeyDown}
              whileHover={!disabled ? { scale: 1.01 } : undefined}
              whileTap={!disabled ? { scale: 0.98 } : undefined}
              transition={{ type: 'spring', stiffness: 450, damping: 28 }}
              className={`w-full h-full px-5 py-3 flex items-center justify-between text-corps font-bold text-encre outline-none ${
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
              <ChevronDown className="size-4 text-encre-2 shrink-0 ml-2" />
            </motion.button>
          ) : (
            <div className="flex flex-col gap-1.5 w-full">
              {options.map((option, index) => {
                const isSelected = option.value === value;

                return (
                  <motion.button
                    layout="position"
                    key={String(option.value)}
                    type="button"
                    role="option"
                    aria-selected={isSelected}
                    disabled={option.disabled}
                    onClick={() => !option.disabled && handleSelect(option.value)}
                    initial={{ opacity: 0, y: -4 }}
                    animate={{ opacity: 1, y: 0 }}
                    transition={{
                      type: 'spring',
                      stiffness: 500,
                      damping: 32,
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
            </div>
          )}
        </motion.div>
      </div>

      {error && <small className="text-mini text-sur-rose font-bold">{error}</small>}
    </div>
  );
}
