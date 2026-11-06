'use client';

import type { ReactNode } from 'react';
import { usePathname } from 'next/navigation';
import { motion, AnimatePresence } from 'framer-motion';
import { Sidebar } from '@/components/layout/Sidebar';
import type { UserDTO } from '@/models/User';

export interface AppShellProps {
  user: UserDTO;
  schoolName?: string;
  children: ReactNode;
}

/**
 * Shell applicatif global unifiant le menu latéral gauche (Sidebar)
 * et la zone de contenu principal.
 * Masque automatiquement la barre de navigation sur la page détail d'un élève (/secure/eleves/[id] ou /eleves/[id])
 * avec une transition fluide et synchronisée Framer Motion sans superposition ni décalage de layout.
 */
export function AppShell({ user, children }: AppShellProps) {
  const pathname = usePathname();
  const isStudentDetailPage =
    /^\/secure\/eleves\/[^/]+$/.test(pathname) || /^\/eleves\/[^/]+$/.test(pathname);

  return (
    <div className="min-h-screen w-full flex bg-fond text-encre relative overflow-x-hidden">
      {/* Menu latéral gauche avec slide latéral fluide et réservation d'espace sans superposition */}
      <AnimatePresence initial={false}>
        {!isStudentDetailPage && (
          <motion.div
            key="sidebar-wrapper"
            initial={{ width: 0, opacity: 0 }}
            animate={{ width: 'auto', opacity: 1 }}
            exit={{ width: 0, opacity: 0 }}
            transition={{ type: 'spring', stiffness: 350, damping: 28 }}
            className="shrink-0 overflow-hidden"
          >
            <div className="w-28 md:w-32 h-screen p-4 sticky top-0 flex flex-col">
              <Sidebar
                user={user}
                className="h-full w-full bg-surface rounded-xl flex flex-col items-center justify-between py-6"
              />
            </div>
          </motion.div>
        )}
      </AnimatePresence>

      {/* Zone de contenu principal en flex-1 occupant tout l'espace disponible */}
      <motion.main
        layout
        transition={{ type: 'spring', stiffness: 350, damping: 28 }}
        className="flex-1 min-w-0 w-full p-6 md:p-10"
      >
        {children}
      </motion.main>
    </div>
  );
}
