'use client';

import { createContext, useContext, useEffect, useState, type ReactNode } from 'react';
import { MotionConfig } from 'framer-motion';
import { getStoredAnimations, applyAnimations } from '@/utils/theme';

export interface AnimationContextValue {
  animationsEnabled: boolean;
  setAnimationsEnabled: (enabled: boolean) => void;
  toggleAnimations: () => void;
}

const AnimationContext = createContext<AnimationContextValue>({
  animationsEnabled: true,
  setAnimationsEnabled: () => {},
  toggleAnimations: () => {},
});

/**
 * Hook personnalisé pour accéder à la configuration globale des animations.
 */
export function useAnimationConfig(): AnimationContextValue {
  return useContext(AnimationContext);
}

export interface AnimationProviderProps {
  children: ReactNode;
  initialEnabled?: boolean;
}

/**
 * Fournisseur racine de configuration globale des animations.
 * Contrôle Framer Motion via MotionConfig (reducedMotion & transition duration: 0)
 * et synchronise l'attribut data-reduced-motion sur <html>.
 */
export function AnimationProvider({
  children,
  initialEnabled = true,
}: AnimationProviderProps) {
  const [animationsEnabled, setAnimationsEnabledState] = useState<boolean>(initialEnabled);

  useEffect(() => {
    // Initialisation depuis le stockage local (ou repli sur initialEnabled)
    const stored = getStoredAnimations();
    setAnimationsEnabledState(stored);
    applyAnimations(stored);

    // Écoute de l'événement personnalisé pour synchronisation inter-composants
    const handleChanged = (e: Event) => {
      const customEvent = e as CustomEvent<boolean>;
      if (typeof customEvent.detail === 'boolean') {
        setAnimationsEnabledState(customEvent.detail);
      }
    };

    window.addEventListener('cime:animations-changed', handleChanged);
    return () => {
      window.removeEventListener('cime:animations-changed', handleChanged);
    };
  }, []);

  const setAnimationsEnabled = (enabled: boolean) => {
    setAnimationsEnabledState(enabled);
    applyAnimations(enabled);
  };

  const toggleAnimations = () => {
    const next = !animationsEnabled;
    setAnimationsEnabled(next);
  };

  return (
    <AnimationContext.Provider
      value={{
        animationsEnabled,
        setAnimationsEnabled,
        toggleAnimations,
      }}
    >
      <MotionConfig
        reducedMotion={animationsEnabled ? 'user' : 'always'}
        transition={animationsEnabled ? undefined : { duration: 0 }}
      >
        {children}
      </MotionConfig>
    </AnimationContext.Provider>
  );
}
