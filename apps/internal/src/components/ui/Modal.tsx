'use client';

import { useEffect, type ReactNode } from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import { X } from 'lucide-react';

export interface ModalProps {
  isOpen: boolean;
  onClose: () => void;
  title?: string;
  children: ReactNode;
  maxWidth?: string;
}

export function Modal({ isOpen, onClose, title, children, maxWidth = 'max-w-lg' }: ModalProps) {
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
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4">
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

          {/* Contenu de la modale */}
          <motion.div
            role="dialog"
            aria-modal="true"
            initial={{ opacity: 0, scale: 0.94, y: 12 }}
            animate={{ opacity: 1, scale: 1, y: 0 }}
            exit={{ opacity: 0, scale: 0.94, y: 12 }}
            transition={{ type: 'spring', stiffness: 350, damping: 25 }}
            className={`relative w-full ${maxWidth} bg-surface rounded-xl ring-2 ring-inset ring-trait p-7 flex flex-col gap-6 z-10`}
          >
            <div className="flex items-center justify-between gap-4">
              {title && <h2 className="font-titre text-section text-encre">{title}</h2>}
              <motion.button
                type="button"
                onClick={onClose}
                aria-label="Fermer la boîte de dialogue"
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

            <div className="flex flex-col gap-4">{children}</div>
          </motion.div>
        </div>
      )}
    </AnimatePresence>
  );
}
