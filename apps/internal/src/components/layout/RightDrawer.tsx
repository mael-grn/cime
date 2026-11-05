'use client';

import { useState, useEffect, type ReactNode } from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import { X } from 'lucide-react';

export interface RightDrawerProps {
  isOpen: boolean;
  onClose: () => void;
  title: string;
  subtitle?: string;
  children: ReactNode;
  width?: string;
}

/**
 * Menu latéral coulissant à droite (Right Drawer / Sheet).
 * Entièrement animé par ressorts Framer Motion sans aucune transition CSS.
 */
export function RightDrawer({
  isOpen,
  onClose,
  title,
  subtitle,
  children,
  width = 'max-w-xl',
}: RightDrawerProps) {
  // Maintien du contenu en mémoire pour permettre une fermeture fluide et animée partout
  const [cachedTitle, setCachedTitle] = useState(title);
  const [cachedSubtitle, setCachedSubtitle] = useState(subtitle);
  const [cachedChildren, setCachedChildren] = useState(children);

  useEffect(() => {
    if (isOpen) {
      setCachedTitle(title);
      setCachedSubtitle(subtitle);
      setCachedChildren(children);
    }
  }, [isOpen, title, subtitle, children]);

  // Fermeture par touche Echap
  useEffect(() => {
    const handleKeyDown = (event: KeyboardEvent) => {
      if (event.key === 'Escape') {
        onClose();
      }
    };
    if (isOpen) {
      document.addEventListener('keydown', handleKeyDown);
    }
    return () => {
      document.removeEventListener('keydown', handleKeyDown);
    };
  }, [isOpen, onClose]);

  return (
    <AnimatePresence>
      {isOpen && (
        <motion.div
          key="right-drawer-portal"
          className="fixed inset-0 z-50 overflow-hidden"
        >
          {/* Arrière-plan assombri et flouté avec transition progressive d'opacité et de flou */}
          <motion.div
            key="right-drawer-backdrop"
            initial={{
              opacity: 0,
              backdropFilter: 'blur(0px)',
            }}
            animate={{
              opacity: 1,
              backdropFilter: 'blur(16px)',
            }}
            exit={{
              opacity: 0,
              backdropFilter: 'blur(0px)',
            }}
            transition={{ duration: 0.35, ease: [0.16, 1, 0.3, 1] }}
            onClick={onClose}
            className="fixed inset-0 bg-rideau"
            aria-hidden="true"
          />

          {/* Panneau latéral flottant à droite avec marges et coins arrondis, sans ombre */}
          <div className="fixed inset-y-0 right-0 max-w-full flex pl-6 pointer-events-none p-3 sm:p-4">
            <motion.aside
              key="right-drawer-panel"
              role="dialog"
              aria-modal="true"
              aria-label={cachedTitle}
              initial={{ x: '105%' }}
              animate={{ x: '0%' }}
              exit={{ x: '105%' }}
              transition={{
                type: 'spring',
                stiffness: 350,
                damping: 34,
                mass: 0.8,
              }}
              className={`w-screen ${width} bg-surface rounded-3xl pointer-events-auto flex flex-col overflow-hidden`}
            >
              {/* En-tête du tiroir */}
              <div className="h-20 px-7 border-b border-trait flex items-center justify-between shrink-0">
                <div className="flex flex-col">
                  <h2 className="font-titre text-section text-encre font-bold">{cachedTitle}</h2>
                  {cachedSubtitle && <p className="text-mini text-encre-2 font-texte">{cachedSubtitle}</p>}
                </div>

                <motion.button
                  type="button"
                  onClick={onClose}
                  aria-label="Fermer le panneau latéral"
                  initial={{ borderRadius: 20 }}
                  animate={{ borderRadius: 20 }}
                  whileHover={{ scale: 1.1, borderRadius: 10 }}
                  whileTap={{ scale: 0.9, borderRadius: 6 }}
                  transition={{ type: 'spring', stiffness: 450, damping: 25 }}
                  className="grid place-items-center size-10 bg-surface-2 text-encre cursor-pointer outline-none focus-visible:ring-2 focus-visible:ring-primaire ml-auto"
                >
                  <X className="size-5" />
                </motion.button>
              </div>

              {/* Corps du tiroir */}
              <div className="flex-1 overflow-y-auto p-7 flex flex-col gap-6">{cachedChildren}</div>
            </motion.aside>
          </div>
        </motion.div>
      )}
    </AnimatePresence>
  );
}
