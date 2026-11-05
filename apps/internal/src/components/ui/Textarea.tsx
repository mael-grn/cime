'use client';

import {
  forwardRef,
  useId,
  useState,
  type FocusEvent,
  type ReactNode,
} from 'react';
import { motion, type HTMLMotionProps } from 'framer-motion';

export interface TextareaProps
  extends HTMLMotionProps<'textarea'> {
  label?: ReactNode;
  error?: string;
  helperText?: string;
  sizeVariant?: 'sm' | 'md' | 'lg';
  containerClassName?: string;
}

/**
 * Composant Textarea global conforme à la charte Material 3 Expressive (DESIGN.md).
 *
 * Caractéristiques :
 * - Morphing de forme par ressorts Framer Motion : rounded-champ (18px) au repos -> rounded-xl (26/28px) au focus.
 * - Transitions fluides au clic/focus avec micro-expansion (scale spring).
 * - Couleurs issues du thème : bg-surface-2 au repos -> bg-surface + ring-primaire au focus.
 * - Support des états d'erreur (aria-invalid / error -> bg-rose, ring-sur-rose).
 * - Prise en charge optionnelle d'un label accessible et de messages d'aide/erreur.
 */
export const Textarea = forwardRef<HTMLTextAreaElement, TextareaProps>(function Textarea(
  {
    id,
    label,
    error,
    helperText,
    sizeVariant = 'md',
    containerClassName = '',
    className = '',
    disabled = false,
    onFocus,
    onBlur,
    ...rest
  },
  ref
) {
  const [isFocused, setIsFocused] = useState(false);
  const generatedId = useId();
  const textareaId = id || generatedId;

  const isInvalid = Boolean(
    error || rest['aria-invalid'] === true || rest['aria-invalid'] === 'true'
  );

  const radiusConfig = {
    sm: { resting: 14, focus: 20 },
    md: { resting: 18, focus: 26 },
    lg: { resting: 18, focus: 28 },
  }[sizeVariant];

  const sizeClasses = {
    sm: 'min-h-20 p-3 text-corps',
    md: 'min-h-28 p-4 text-corps-l',
    lg: 'min-h-36 p-5 text-corps-l',
  }[sizeVariant];

  // Gestion des états de couleur et d'anneau (DESIGN.md Section 8.7)
  let stateClasses = 'bg-surface-2 text-encre ring-1 ring-inset ring-trait/40 hover:ring-trait';

  if (disabled) {
    stateClasses =
      'bg-surface-2 text-encre-2 opacity-60 cursor-not-allowed ring-1 ring-inset ring-trait/30';
  } else if (isInvalid) {
    stateClasses =
      'bg-rose text-encre ring-2 ring-inset ring-sur-rose';
  } else if (isFocused) {
    stateClasses =
      'bg-surface text-encre ring-2 ring-inset ring-primaire';
  }

  const handleFocus = (e: FocusEvent<HTMLTextAreaElement>) => {
    setIsFocused(true);
    onFocus?.(e);
  };

  const handleBlur = (e: FocusEvent<HTMLTextAreaElement>) => {
    setIsFocused(false);
    onBlur?.(e);
  };

  const textareaElement = (
    <motion.textarea
      ref={ref}
      id={textareaId}
      disabled={disabled}
      aria-invalid={isInvalid}
      onFocus={handleFocus}
      onBlur={handleBlur}
      initial={false}
      animate={{
        borderRadius: isFocused ? radiusConfig.focus : radiusConfig.resting,
        scale: isFocused ? 1.008 : 1,
      }}
      whileHover={disabled ? undefined : { scale: isFocused ? 1.008 : 1.003 }}
      whileTap={disabled ? undefined : { scale: 0.995 }}
      transition={{ type: 'spring', stiffness: 450, damping: 26 }}
      className={`w-full font-texte font-bold outline-none placeholder:text-encre-2 placeholder:font-normal resize-y select-text ${sizeClasses} ${stateClasses} ${className}`}
      {...rest}
    />
  );

  const hasWrapper = Boolean(label || error || helperText || containerClassName);

  if (hasWrapper) {
    return (
      <div className={`flex flex-col gap-1.5 ${containerClassName}`}>
        {label && (
          <label htmlFor={textareaId} className="text-etiquette text-encre-2">
            {label}
          </label>
        )}
        {textareaElement}
        {error && <small className="text-mini text-sur-rose">{error}</small>}
        {!error && helperText && (
          <small className="text-mini text-encre-2">{helperText}</small>
        )}
      </div>
    );
  }

  return textareaElement;
});

Textarea.displayName = 'Textarea';
