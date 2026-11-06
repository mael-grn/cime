'use client';

import { useEffect, type ReactNode } from 'react';
import { motion, AnimatePresence } from 'framer-motion';

export interface ModalProps {
  isOpen: boolean;
  onClose: () => void;
  title?: string;
  headerAction?: ReactNode;
  footer?: ReactNode;
  children: ReactNode;
  maxWidth?: string;
  layout?: boolean | 'position' | 'size';
}

export function Modal({
  isOpen,
  onClose,
  title,
  headerAction,
  footer,
  children,
  maxWidth = 'max-w-lg',
  layout = true,
}: ModalProps) {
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
            layout={layout}
            role="dialog"
            aria-modal="true"
            initial={{ opacity: 0, scale: 0.94, y: 12 }}
            animate={{ opacity: 1, scale: 1, y: 0 }}
            exit={{ opacity: 0, scale: 0.94, y: 12 }}
            transition={{ type: 'spring', stiffness: 350, damping: 25 }}
            className={`relative w-full ${maxWidth} bg-surface rounded-xl p-7 flex flex-col gap-6 z-10`}
          >
            {(title || headerAction) && (
              <div className="flex items-center justify-between gap-4">
                {title ? (
                  <h2 className="font-titre text-section text-encre">{title}</h2>
                ) : (
                  <div />
                )}
                {headerAction}
              </div>
            )}

            <div className="flex flex-col gap-4">{children}</div>

            {footer && (
              <div className="w-full rounded-full bg-accent text-sur-accent p-2 flex items-center justify-between gap-3 mt-1">
                {footer}
              </div>
            )}
          </motion.div>
        </div>
      )}
    </AnimatePresence>
  );
}
