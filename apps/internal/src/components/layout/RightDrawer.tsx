'use client';

import { useEffect, type ReactNode } from 'react';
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
  width = 'max-w-md',
}: RightDrawerProps) {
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
        <div className="fixed inset-0 z-50 overflow-hidden">
          {/* Arrière-plan opacifié plat */}
          <motion.div
            initial={{ opacity: 0 }}
            animate={{ opacity: 0.5 }}
            exit={{ opacity: 0 }}
            transition={{ duration: 0.2 }}
            onClick={onClose}
            className="fixed inset-0 bg-encre"
            aria-hidden="true"
          />

          {/* Panneau coulissant depuis la droite */}
          <div className="fixed inset-y-0 right-0 max-w-full flex pl-10 pointer-events-none">
            <motion.aside
              role="dialog"
              aria-modal="true"
              aria-label={title}
              initial={{ x: '100%' }}
              animate={{ x: 0 }}
              exit={{ x: '100%' }}
              transition={{ type: 'spring', stiffness: 380, damping: 32 }}
              className={`w-screen ${width} bg-surface border-l border-trait pointer-events-auto flex flex-col shadow-none`}
            >
              {/* En-tête du tiroir */}
              <div className="h-20 px-7 border-b border-trait flex items-center justify-between shrink-0">
                <div className="flex flex-col">
                  <h2 className="font-titre text-section text-encre font-bold">{title}</h2>
                  {subtitle && <p className="text-mini text-encre-2 font-texte">{subtitle}</p>}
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
              <div className="flex-1 overflow-y-auto p-7 flex flex-col gap-6">{children}</div>
            </motion.aside>
          </div>
        </div>
      )}
    </AnimatePresence>
  );
}
